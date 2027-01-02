"""Layers: what turns a plain base building into one that belongs to its land (Grigor 12-30: "each building could have the
base layer and then have an artistic layer that could be attached to it, so it could match different biomes ... sub
layers that could be interchangeable").

    python3 blender/pixel_town/layers.py <out> [building+style.slot,...] [--sheet]

A layer is drawn over its base building in the same place with the base cut out of it (Cycles holdout), so the game lays
the two pictures on the same ground point and any layer goes with any base of the same shape. Slots, each its own picture:
    wall   what is built onto the walls and grows or piles up at their feet
    roof   what sits on top: this is what changes the outline
    front  the way in: porch or pergola, lanterns
Styles are written against SHAPE (walls, doors, windows), never against one building, so a new building gets every style
by adding its SHAPE line, and a new biome gets every building by adding three functions to STYLES.
    forest   fieldstone feet, split boards, steep shingled roofs with moss, stone chimney, timber porch
    fell     thick grey walls with lichen, thatch roped down against the wind, a storm porch
    canyon   cut sandstone laid in the cliff's own bands, flat roofs lived on, a stone portal with brush over it
    desert   hand-smoothed clay over the old panels, wind catcher, reed shade, glazed tile round the door, blown sand
"""
import json
import math
import os
import random
import sys

import bpy
import numpy as np
from mathutils import Euler, Matrix, Vector, noise
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import town as T  # noqa: E402
import shapes as SH  # noqa: E402

C = T.C

# walls x0 y0 x1 y1, h = where they end, gable = (ridge height, eave height, overhang) for bases with a pitched roof of
# their own; door x, width; win x (or y), sill-to-head middle z, w, h; keep = other things on the face to leave in sight
SHAPE = {
    "town_hab": {"w": (-6, -4.5, 6, 4.5), "h": 4.2, "door": [(-2.5, 1.1, 2.4)], "S": [(0.8, 1.6, 1.4, 1.0), (3.6, 1.6, 1.4, 1.0)],
                 "W": [(0.0, 1.6, 1.4, 1.0)]},
    "town_conthome": {"w": (-6, -1.5, 6, 1.5), "h": 2.85, "door": [(1.5, 1.1, 2.4)], "porch": (-4.0, 2.0, 2.2, 2.65), "S": [(-2.5, 1.9, 1.8, 0.8)], "W": []},
    "town_shed": {"w": (-5, -3.5, 5, 3.5), "h": 4.5, "door": [(0.0, 9.3, 4.5)], "S": [], "W": [], "small": True, "front": False},
    "town_garage": {"w": (-6, -5, 6, 5), "h": 5.0, "door": [(-1.5, 5.2, 4.7), (4.0, 1.1, 2.4)], "S": [(4.0, 3.6, 1.4, 0.8), (2.5, 4.4, 2.0, 0.5)],
                    "W": [(1.5, 2.0, 2.0, 1.0)]},
    "town_cabin": {"w": (-5.7, -4.2, 5.7, 4.2), "h": 3.0, "gable": (4.92, 3.05, 6.15, 4.5), "door": [(-1.0, 1.1, 2.4)], "porch": (-3.5, 1.5, 1.6, 2.7),
                   "S": [(2.4, 1.6, 1.6, 1.0), (-4.0, 1.6, 1.0, 1.0)], "W": [(1.0, 1.6, 1.4, 1.0)]},
    "town_store": {"w": (-7.5, -4.5, 7.5, 4.5), "h": 4.0, "door": [(3.5, 1.1, 2.4), (-2.5, 4.3, 3.3)], "S": [(5.5, 3.3, 2.2, 0.5)], "W": [], "main": 1},
    "town_cantina": {"w": (-7.5, -6.0, 7.5, 6.0), "h": 4.5, "door": [(-2.0, 1.6, 2.4)], "porch": (-4.5, 0.5, 2.1, 2.9),
                     "S": [(2.6, 1.7, 2.2, 1.3), (5.4, 1.7, 2.2, 1.3), (0.5, 4.0, 4.1, 0.75)], "W": [(-2.0, 1.7, 2.2, 1.3), (2.4, 1.7, 2.2, 1.3)]},
    "town_office": {"w": (-6, -3, 6, 3), "h": 6.0, "door": [(-3.5, 1.1, 2.5)], "porch": (-4.4, -2.6, 0.6, 2.4),
                    "S": [(-0.5, 1.4, 1.4, 1.0), (2.2, 1.4, 1.4, 1.0), (4.6, 1.4, 1.4, 1.0), (-4.6, 4.3, 1.4, 1.0), (-2.0, 4.3, 1.4, 1.0), (0.6, 4.3, 1.4, 1.0),
                          (3.2, 4.3, 1.4, 1.0), (1.0, 5.55, 3.2, 0.5)], "W": [(-1.2, 1.4, 1.4, 1.0), (1.2, 4.3, 1.4, 1.0), (-1.2, 4.3, 1.4, 1.0)]},
}

SHAPE.update(SH.SHAPE)


class Batch:
    """Many small parts as one mesh per colour (a thousand boards as objects would take minutes)."""
    def __init__(self, b):
        self.b, self.d, self.z0 = b, {}, 0.0

    def _add(self, key, rgb, vs, fs, smooth):
        e = self.d.setdefault((key, smooth), (rgb, [], []))
        n = len(e[1])
        e[1].extend(vs)
        e[2].extend([tuple(i + n for i in f) for f in fs])

    def box(self, key, rgb, c, s, rot=(0, 0, 0), jag=0.0, rng=None):
        m = Matrix.Translation(c) @ Euler(rot).to_matrix().to_4x4()
        vs = []
        for x in (-.5, .5):
            for y in (-.5, .5):
                for z in (-.5, .5):
                    q = Vector((x * s[0], y * s[1], z * s[2]))
                    if jag:
                        q += Vector([rng.uniform(-jag, jag) for _ in range(3)])
                    vs.append(tuple(m @ q))
        self._add(key, rgb, vs, [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)], False)

    def rod(self, key, rgb, a, c, r0, r1=None, n=7):
        a, c = Vector(a), Vector(c)
        r1 = r0 if r1 is None else r1
        q = (c - a).to_track_quat("Z", "Y").to_matrix()
        vs = [tuple(p + q @ Vector((math.cos(i / n * math.tau) * r, math.sin(i / n * math.tau) * r, 0))) for p, r in ((a, r0), (c, r1)) for i in range(n)]
        self._add(key, rgb, vs, [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)] + [tuple(range(n))[::-1], tuple(range(n, 2 * n))], False)

    def blob(self, key, rgb, c, s, seed=0, rough=0.18, n=8):
        vs, fs = [], []
        for j in range(n // 2 + 1):
            for i in range(n):
                t, p = j / (n // 2) * math.pi, i / n * math.tau
                q = Vector((math.sin(t) * math.cos(p), math.sin(t) * math.sin(p), math.cos(t)))
                q *= 1.0 + rough * noise.noise(q * 1.7 + Vector((seed * 3.1, seed * 1.7, 0)))* 2.0
                vs.append((c[0] + q.x * s[0] * .5, c[1] + q.y * s[1] * .5, c[2] + q.z * s[2] * .5))
        for j in range(n // 2):
            for i in range(n):
                fs.append((j * n + i, (j + 1) * n + i, (j + 1) * n + (i + 1) % n, j * n + (i + 1) % n))
        self._add(key, rgb, vs, fs, True)

    def grid(self, key, rgb, f, nu, nv, smooth=True):
        """a surface f(u, v) -> point, u and v 0..1"""
        vs = [tuple(f(i / nu, j / nv)) for j in range(nv + 1) for i in range(nu + 1)]
        self._add(key, rgb, vs, [(j * (nu + 1) + i, j * (nu + 1) + i + 1, (j + 1) * (nu + 1) + i + 1, (j + 1) * (nu + 1) + i) for j in range(nv) for i in range(nu)], smooth)

    def patch(self, key, rgb, f, keep, nu, nv):
        """the parts of a surface where keep(u, v) > 0"""
        vs = [tuple(f(i / nu, j / nv)) for j in range(nv + 1) for i in range(nu + 1)]
        ok = [keep(i / nu, j / nv) > 0 for j in range(nv + 1) for i in range(nu + 1)]
        n = nu + 1
        fs = [(j * n + i, j * n + i + 1, (j + 1) * n + i + 1, (j + 1) * n + i) for j in range(nv) for i in range(nu)
              if ok[j * n + i] + ok[j * n + i + 1] + ok[(j + 1) * n + i] + ok[(j + 1) * n + i + 1] >= 2]
        self._add(key, rgb, vs, fs, True)

    def done(self, grads={}):
        for (key, smooth), (rgb, vs, fs) in self.d.items():
            me = bpy.data.meshes.new(key)
            me.from_pydata(vs, [], fs)
            me.update()
            if smooth:
                me.polygons.foreach_set("use_smooth", [True] * len(fs))
            ob = bpy.data.objects.new(key, me)
            bpy.context.collection.objects.link(ob)
            ob.location.z = self.z0
            ob.data.materials.append(self.b.m("L_" + key, rgb, **grads.get(key, {})))
            C.attach(ob, self.b.root)
        self.d = {}


def frame(a, d, n):
    """the turn that lays a box's x, y, z along these three (never a mirrored one: those came out crossed)"""
    if a.cross(d).dot(n) < 0:
        a = -a
    return Matrix((a, d, n)).transposed().to_euler()


def tone(rgb, k):
    return tuple(min(1.0, max(0.0, c * k)) for c in rgb)


def shades(rng, name, rgb, ks=(0.84, 0.94, 1.0, 1.08)):
    i = rng.randrange(len(ks))
    return "%s%d" % (name, i), tone(rgb, ks[i])


def openings(s, face):
    """what must stay in sight on a wall: (from, to, bottom, top)"""
    o = [(x - w / 2 - .12, x + w / 2 + .12, z - h / 2 - .16, z + h / 2 + .12) for x, z, w, h in s[face]]
    if face == "S":
        o += [(x - w / 2 - .16, x + w / 2 + .16, 0.0, h + .05) for x, w, h in s["door"]]
    return o


def free_runs(s, face, x0, x1):
    """the heights left free on the strip x0..x1 of a wall, bottom up"""
    cut = sorted((b, t) for a, c, b, t in openings(s, face) if a < x1 and c > x0)
    out, z = [], 0.0
    for b, t in cut:
        if b > z + .1:
            out.append((z, b))
        z = max(z, t)
    if z < s["h"] - .1:
        out.append((z, s["h"]))
    return out


def on(s, face, t, out, z):
    """a point on a wall: t along it, out in front of it, z up"""
    x0, y0, x1, y1 = s["w"]
    return (t, y0 - out, z) if face == "S" else (x0 - out, t, z)


def span(s, face):
    x0, y0, x1, y1 = s["w"]
    return (x0, x1) if face == "S" else (y0, y1)


# ------------------------------------------------------------------ forest: stone feet, split timber, shingles, moss
STONE = (0.46, 0.46, 0.43)
BOARD = (0.47, 0.35, 0.24)
LOG = (0.38, 0.27, 0.18)
SHINGLE = (0.33, 0.31, 0.29)
MOSS = (0.36, 0.45, 0.20)
FERN = (0.28, 0.42, 0.20)
LANTERN = (1.0, 0.72, 0.34)


def lantern(b, k, x, y, z, col=LANTERN):
    k.box("iron", (0.16, 0.15, 0.15), (x, y, z + .2), (.24, .24, .06))
    k.box("iron", (0.16, 0.15, 0.15), (x, y, z - .17), (.22, .22, .05))
    b.box((x, y, z), (.17, .17, .28), b.m("lampglow", col), glow=True)


def fern(k, rng, x, y, z, r=.5):
    for i in range(9):
        a = rng.uniform(0, math.tau)
        l = r * rng.uniform(.7, 1.1)
        key, c = shades(rng, "fern", FERN, (.8, 1.0, 1.2))
        m = Vector((x + math.cos(a) * l * .55, y + math.sin(a) * l * .55, z + l * .75))
        k.rod(key, c, (x, y, z), m, .035, .09, 4)
        k.rod(key, c, m, (x + math.cos(a) * l * 1.1, y + math.sin(a) * l * 1.1, z + l * .5), .09, .01, 4)


def forest_wall(b, k, s, rng):
    for face in "SW":
        a, e = span(s, face)
        yaw = 0 if face == "S" else math.pi / 2
        # boards of all widths, their feet at different heights over the stone
        t = a + .1
        while t < e - .1:
            w = min(rng.uniform(.26, .5), e - .1 - t)
            for z0, z1 in free_runs(s, face, t, t + w):
                if z0 == 0.0:
                    z0 = .3
                if z1 - z0 < .12:
                    continue
                key, c = shades(rng, "board", BOARD, (.76, .88, .97, 1.08, 1.18))
                k.box(key, c, on(s, face, t + w / 2, .07 + rng.uniform(0, .03), (z0 + z1) / 2), (w - .045, .07, z1 - z0), (0, 0, yaw))
            t += w
        # fieldstone feet, two uneven courses
        if s.get("feet") is False:
            k.rod("log", LOG, on(s, face, a - .3, .12, .16), on(s, face, e + .3, .12, .16), .2, n=9)
        for course, (z, big) in enumerate(((.22, .62), (.62, .46)) if s.get("feet") is not False else ()):
            t = a - .15 + course * .3
            while t < e + .1:
                w = rng.uniform(.6, 1.25) * big * 1.35
                clash = any(p < t + w and q > t for p, q, bo, _ in openings(s, face) if bo < .3)
                if not clash and not (course and rng.random() < .3):
                    key, c = shades(rng, "stone", STONE, (.78, .92, 1.03, 1.16))
                    k.blob(key, c, on(s, face, t + w / 2, .13, z), (w * 1.08, .5, big * 1.05) if face == "S" else (.5, w * 1.08, big * 1.05), rng.random() * 99)
                    if rng.random() < .3:
                        k.blob("moss", MOSS, on(s, face, t + w / 2, .2, z + big * .42), (w * .8, .42, .2) if face == "S" else (.42, w * .8, .2), rng.random() * 99)
                t += w
        # window frames of heavy timber, shutters and a box of ferns
        for x, z, w, h in s[face]:
            if z - h / 2 > 2.6 and h < .9:
                continue            # (a sign)
            k.box("log", LOG, on(s, face, x, .16, z + h / 2 + .16), (w + .6, .2, .2), (0, 0, yaw))
            k.box("log", LOG, on(s, face, x, .2, z - h / 2 - .17), (w + .4, .3, .13), (0, 0, yaw))
            for q in (-1, 1):
                k.box("shutter", (0.24, 0.36, 0.33), on(s, face, x + q * (w / 2 + .3), .17, z), (.4, .07, h + .1), (0, 0, yaw))
                for i in range(3):
                    k.box("shutter_d", (0.18, 0.28, 0.26), on(s, face, x + q * (w / 2 + .3), .215, z + (i - 1) * h * .3), (.32, .03, .05), (0, 0, yaw))
            if z < 2.6:
                for i in range(3):
                    p = on(s, face, x + (i - 1) * w * .3, .32, z - h / 2 - .1)
                    fern(k, rng, p[0], p[1], p[2], .26)
    # corner logs
    x0, y0, x1, y1 = s["w"]
    for x, y in ((x0, y0), (x1, y0), (x0, y1)):
        k.rod("log", LOG, (x - .06 * (x < 0), y - .06, 0), (x - .06 * (x < 0), y - .06, s["h"]), .2, .17, 9)
    if s.get("feet") is False:
        return
    # firewood stacked against the west wall, cut ends out
    ws = [q for q in s["W"] if q[1] < 2.6]
    y = y1 - 2.0 if not ws or ws[0][0] < y1 - 2.6 else y0 + 1.8
    for j in range(6):
        for i in range(9 - (j == 5) * 4):
            key, c = shades(rng, "end", (0.70, 0.55, 0.36), (.8, .95, 1.1))
            yy = y - 1.25 + i * .29 + (j % 2) * .14
            k.rod("bark", (0.33, 0.25, 0.19), (x0 - .2, yy, .22 + j * .25), (x0 - .85, yy, .22 + j * .25), .14, n=7)
            k.rod(key, c, (x0 - .85, yy, .22 + j * .25), (x0 - .88, yy, .22 + j * .25), .115, n=7)
    # ferns and moss at the feet, thicker at the corners; a climber on the corner by the camera
    for i in range(9):
        face = "SW"[i % 2]
        a, e = span(s, face)
        t = rng.choice((rng.uniform(a, a + 1.6), rng.uniform(e - 1.8, e), rng.uniform(a, e)))
        if any(p - .4 < t < q + .4 and bo < .3 for p, q, bo, _ in openings(s, face)) or (face == "W" and abs(t - y) < 1.8):
            continue
        p = on(s, face, t, .62, 0)
        fern(k, rng, p[0], p[1], 0, rng.uniform(.45, .8))
    cx, top = x1 - .7, s["h"] * .92
    for i in range(110):
        z = rng.uniform(.2, top)
        x = cx + rng.gauss(0, .55 * (1.1 - z / top * .7)) + math.sin(z * 1.3) * .25
        if x > x1 + .1 or any(p < x < q and bo < z < tp for p, q, bo, tp in openings(s, "S")):
            continue
        key, c = shades(rng, "ivy", (0.27, 0.40, 0.17), (.72, .9, 1.1, 1.3))
        k.blob(key, c, (x, y0 - .2, z), (.3, .16, .26), i, n=5)


def shingles(k, rng, p0, along, down, length, slope, n0, thick=.07, name="shin", rgb=SHINGLE, step=.42, wide=(.34, .62), rag=.07):
    """rows of split shingles on a plane: p0 = ridge corner, along / down = unit vectors, n0 = the plane's normal"""
    rows = int(slope / step)
    rm = frame(along, down, n0)
    for j in range(rows, -1, -1):
        t = rng.uniform(-.3, 0)
        while t < length:
            w = rng.uniform(*wide)
            a, e = max(t, 0), min(t + w, length)
            if e - a > .08:
                key, c = shades(rng, name, rgb, (.74, .86, .96, 1.06, 1.22))
                l = step * 1.33 + rng.uniform(-.03, rag)
                c0 = p0 + along * ((a + e) / 2) + down * (j * step + l / 2 - .06) + n0 * (.04 + thick * .5 + rng.uniform(0, .02))
                k.box(key, c, c0, (e - a - .03, l, thick), rm)
            t += w


def moss_patch(k, rng, p0, along, down, n0, length, slope, n):
    for i in range(n):
        u, v = rng.uniform(0.02, .98) * length, slope * (1 - rng.random() ** 2 * .9)
        for j in range(rng.randrange(4, 9)):
            q = p0 + along * min(length, max(0, u + rng.gauss(0, .4))) + down * min(slope, max(0, v + rng.gauss(0, .28))) + n0 * .13
            key, c = shades(rng, "moss", MOSS, (.8, 1.0, 1.18))
            r = rng.uniform(.25, .62)
            k.blob(key, c, q, (r * 1.3, r, .16), i * 9 + j, n=6)


def gable(k, rng, x0, x1, ym, half, z_eave, z_ridge, axis="x"):
    """a steep roof, ridge along x (or y): rafters, shingles, ridge logs crossed at the ends"""
    A = Vector((1, 0, 0)) if axis == "x" else Vector((0, 1, 0))
    D = Vector((0, 1, 0)) if axis == "x" else Vector((1, 0, 0))
    sl = math.hypot(half, z_ridge - z_eave)
    base = A * x0 + D * ym + Vector((0, 0, z_ridge))
    for q in (-1, 1):
        down = (D * q * half + Vector((0, 0, z_eave - z_ridge))).normalized()
        n0 = A.cross(down)
        n0 = n0 if n0.z > 0 else -n0
        shingles(k, rng, base, A, down, x1 - x0, sl, n0)
        k.grid("under", tone(LOG, .8), lambda u, v: base + A * u * (x1 - x0) + down * v * sl, 1, 1, False)
        for e, xx in enumerate((x0 + .06, x1 - .06)):      # barge boards, crossed over the ridge
            a = A * xx + D * ym + Vector((0, 0, z_ridge))
            k.box("barge", tone(BOARD, .8), a + down * (sl / 2 - .25) + n0 * .02, (.16, sl + .7, .3) , frame(A, down, n0))
        n = int((x1 - x0) / 1.1)
        for i in range(1, n):                               # rafter ends under the eaves
            a = A * (x0 + i * (x1 - x0) / n) + D * ym + Vector((0, 0, z_ridge)) - n0 * .12
            k.rod("log", LOG, a + down * (sl - .7), a + down * (sl + .16), .08, n=6)
        moss_patch(k, rng, base, A, down, n0, x1 - x0, sl, int((x1 - x0) * sl * .11) + 1)
    k.rod("log", tone(LOG, 1.1), base - A * .25 + Vector((0, 0, .13)), base + A * (x1 - x0 + .25) + Vector((0, 0, .13)), .15, n=8)


def wall_tri(k, rng, x, y0, y1, z0, z1, face="W"):
    """the boarded triangle under a gable"""
    t = y0
    ym, half = (y0 + y1) / 2, (y1 - y0) / 2
    while t < y1 - .05:
        w = min(rng.uniform(.28, .48), y1 - t)
        h = (1 - abs(t + w / 2 - ym) / half) * (z1 - z0)
        key, c = shades(rng, "board", BOARD, (.76, .88, .97, 1.08))
        p = (x, t + w / 2, z0 + h / 2) if face == "W" else (t + w / 2, x, z0 + h / 2)
        k.box(key, c, p, (.08, w - .04, h) if face == "W" else (w - .04, .08, h))
        t += w


def stone_stack(k, rng, x, y, z0, z1, w=1.0):
    z = z0
    while z < z1:
        for dx, dy in ((-1, -1), (0, -1), (1, -1), (-1, 0), (1, 0), (-1, 1), (0, 1), (1, 1)):
            key, c = shades(rng, "stone", STONE, (.74, .9, 1.02, 1.16))
            k.blob(key, c, (x + dx * w * .32, y + dy * w * .32, z + .16), (w * .46, w * .46, .36), rng.random() * 99, n=7)
        z += .3
    k.box("slab", tone(STONE, .8), (x, y, z1 + .1), (w * 1.25, w * 1.25, .14))
    k.box("soot", (0.14, 0.13, 0.13), (x, y, z1 + .2), (w * .5, w * .5, .1))


def small_gable(k, rng, s, y0, y1):
    """a wing's own roof: ridge running to the street, a boarded gable with a little window over the way in"""
    x0, _, x1, _ = s["w"]
    xm, half = (x0 + x1) / 2, (x1 - x0) / 2
    z0, z1 = s["h"] + .12, s["h"] + .4 + half * (1.0 if half < 3.5 else .72)
    if s.get("ridge") == "y":
        gable(k, rng, y0 - .75, y1 + min(3.2, half), xm, half + .7, z0, z1, "y")
        wall_tri(k, rng, y0 - .2, x0, x1, s["h"] + .1, z1 - .35, "S")
        k.box("log", LOG, (xm, y0 - .2, s["h"] + .18), (x1 - x0 + .5, .22, .5))
        k.box("shadow", (0.17, 0.13, 0.12), (xm, y0 - .28, s["h"] + (z1 - s["h"]) * .42), (.6, .06, .7))
    else:
        ym, h2 = (y0 + y1) / 2, (y1 - y0) / 2
        z1 = s["h"] + .4 + h2 * .9
        gable(k, rng, x0 - .75, x1 + .75, ym, h2 + .7, z0, z1)
        wall_tri(k, rng, x0 - .2, y0, y1, s["h"] + .1, z1 - .35)
        k.box("log", LOG, (x0 - .2, ym, s["h"] + .18), (.22, y1 - y0 + .5, .5))
        stone_stack(k, rng, x1 - 1.3, ym - h2 * .3, z1 - 1.2, z1 + .9, .85)


def forest_roof(b, k, s, rng):
    x0, y0, x1, y1 = s["w"]
    ym, half = (y0 + y1) / 2, (y1 - y0) / 2
    if "gable" in s:
        rz, ez, hx, hy = s["gable"]
        z0, z1, half2 = ez - .18, rz + .55, hy + .35
        gable(k, rng, x0 - .8, x1 + .8, ym, half2, z0, z1)
        wall_tri(k, rng, x0 - .1, y0, y1, s["h"] - .1, z1 - .4)
    elif s.get("ridge") == "y" or s.get("small"):
        return small_gable(k, rng, s, y0, y1)
    else:
        z0, z1, half2 = s["h"] + .12, s["h"] + .45 + half * .72, half + .85
        gable(k, rng, x0 - .85, x1 + .85, ym, half2, z0, z1)
        wall_tri(k, rng, x0 - .2, y0, y1, s["h"] + .1, z1 - .35)
        k.box("log", LOG, (x0 - .2, ym, s["h"] + .18), (.22, y1 - y0 + .5, .5))
    # a cross gable over the way in: the front is no longer one straight eave
    d = s["door"][s.get("main", 0)]
    w = max(3.4, d[1] + 1.7)
    gx = min(max(d[0], x0 + w / 2 + .4), x1 - w / 2 - .4)
    fy = y0 - 1.15
    gz1 = z0 + (z1 - z0) * .74
    back = ym - (z1 - gz1) / (z1 - z0) * half2
    # its own two slopes, ridge running north into the main roof
    A, W2 = Vector((0, 1, 0)), w / 2
    zz = gz1 - (gz1 - z0) * 1.0
    sl = math.hypot(W2, gz1 - zz)
    for q in (-1, 1):
        down = Vector((q * W2, 0, zz - gz1)).normalized()
        n0 = Vector((-down.z * q, 0, abs(down.x)))
        n0 = Vector((q * (gz1 - zz), 0, W2)).normalized()
        base = Vector((gx, fy, gz1))
        shingles(k, rng, base, A, down, back - fy, sl, n0)
        k.box("barge", tone(BOARD, .8), base + A * .05 + down * (sl / 2 - .2) + n0 * .02, (.16, sl + .7, .28), frame(A, down, n0))
        moss_patch(k, rng, base, A, down, n0, back - fy, sl, 1)
    k.rod("log", tone(LOG, 1.1), (gx, fy - .3, gz1 + .12), (gx, back, gz1 + .12), .13, n=8)
    wall_tri(k, rng, y0 - .55, gx - W2 + .3, gx + W2 - .3, z0 + .05, gz1 - .3, "S")
    b.box((gx, y0 - .62, z0 + (gz1 - z0) * .36), (.62, .05, .55), b.m("glass", T.GLASS), glow=True)
    k.box("log", LOG, (gx, y0 - .64, z0 + (gz1 - z0) * .36), (.08, .07, .6))
    k.box("log", LOG, (gx, y0 - .64, z0 + (gz1 - z0) * .36), (.66, .07, .08))
    # stone chimney, up past the ridge
    cx = x1 - 2.2 if gx < 1.5 else x0 + 2.4
    cy = ym - half * .32
    stone_stack(k, rng, cx, cy, z0 + (1 - abs(cy - ym) / half2) * (z1 - z0) - .5, z1 + 1.0)


def forest_front(b, k, s, rng):
    y0 = s["w"][1]
    d = s["door"][s.get("main", 0)]
    if "round" in s:
        y0 += .1
    wide = max(3.0, d[1] + 1.3)
    out = 2.3 if "porch" not in s or s["porch"][2] < 1 else s["porch"][2] + .75
    x = d[0] if "porch" not in s else (s["porch"][0] + s["porch"][1]) / 2
    if "porch" in s:
        wide = max(wide, s["porch"][1] - s["porch"][0] + .5)
    x0, x1 = x - wide / 2, x + wide / 2
    big = d[1] > 3
    if not big:                       # a deck of planks with a step down
        t = x0
        while t < x1:
            w = min(rng.uniform(.24, .4), x1 - t)
            key, c = shades(rng, "deck", (0.52, 0.41, 0.29), (.82, .94, 1.05))
            k.box(key, c, (t + w / 2, y0 - out / 2, .26), (w - .035, out + rng.uniform(-.06, .08), .12))
            t += w
        k.box("log", LOG, (d[0], y0 - out - .3, .1), (d[1] + .7, .5, .2))
    z = 2.75 if not big else 3.65
    if "porch" in s and s["porch"][2] > 1:
        z = s["porch"][3] + .15
    for q in (x0 + .15, x1 - .15):     # posts of whole trunk, forked braces
        k.rod("log", tone(LOG, 1.12), (q, y0 - out + .2, 0), (q, y0 - out + .2, z), .15, .12, 9)
        k.blob("stone1", STONE, (q, y0 - out + .2, .14), (.62, .62, .42), q, n=7)
        sgn = 1 if q < x else -1
        k.rod("log", tone(LOG, 1.05), (q, y0 - out + .2, z - 1.0), (q + sgn * .85, y0 - out + .2, z - .05), .075, n=6)
        k.rod("log", tone(LOG, 1.05), (q, y0 - out + .2, z), (q, y0 - .05, z + .3), .09, n=6)
    k.rod("log", tone(LOG, 1.12), (x0 - .35, y0 - out + .2, z), (x1 + .35, y0 - out + .2, z), .13, n=8)
    down = Vector((0, -out - .35, -.62)).normalized()
    A = Vector((1, 0, 0))
    n0 = Vector((0, -.62, out + .35)).normalized()
    p0 = Vector((x0 - .35, y0 + .05, z + .62))
    shingles(k, rng, p0, A, down, x1 - x0 + .7, math.hypot(out + .3, .62), n0)
    moss_patch(k, rng, p0, A, down, n0, x1 - x0 + .7, out + .2, 2)
    lantern(b, k, x0 + .15, y0 - out - .08, z - .55)
    lantern(b, k, x1 - .15, y0 - out - .08, z - .55)
    if not big:                       # a rail on the side away from the steps, a stump to sit on
        for zz in (.62, 1.0):
            k.rod("log", LOG, (x0 + .15, y0 - out + .2, zz), (x0 + .15, y0, zz), .055, n=6)
        k.rod("bark", (0.33, 0.25, 0.19), (x1 - .55, y0 - .6, .3), (x1 - .55, y0 - .6, .78), .25, n=9)
        k.rod("end1", (0.70, 0.55, 0.36), (x1 - .55, y0 - .6, .78), (x1 - .55, y0 - .6, .8), .22, n=9)


# ------------------------------------------------------------------ desert: clay over the old panels, shade, wind and sand
CLAY = (0.79, 0.64, 0.49)
SANDC = (0.80, 0.54, 0.34)
REED = (0.74, 0.61, 0.39)
POLE = (0.44, 0.34, 0.26)
TEAL = (0.20, 0.49, 0.50)
INDIGO = (0.27, 0.32, 0.46)
MADDER = (0.56, 0.29, 0.25)
OCHRE_C = (0.76, 0.55, 0.27)
OAT = (0.86, 0.79, 0.64)


def clay_sheet(k, rng, s, face, seed):
    """plaster smoothed by hand up the wall: thick and leaning at the foot, thin and ragged where it stops"""
    a, e = span(s, face)
    H = s["h"]
    def top(t):
        return H * (.93 + .16 * noise.noise(Vector((t * .33, seed, 0))) + .07 * noise.noise(Vector((t * 1.3, seed, 4))))
    n = int((e - a) / .25)
    m = 14
    for i in range(n):
        t0, t1 = a - .1 + (e - a + .2) * i / n, a - .1 + (e - a + .2) * (i + 1) / n
        for z0, z1 in free_runs(s, face, t0, t1):
            tp = min(z1, top((t0 + t1) / 2))
            if tp - z0 < .15:
                continue
            def f(u, v, z0=z0, tp0=min(z1, top(t0)), tp1=min(z1, top(t1)), t0=t0, t1=t1):
                t = t0 + (t1 - t0) * u
                z = z0 + ((tp0 * (1 - u) + tp1 * u) - z0) * v
                o = .09 + .42 * math.exp(-z * 1.25) + .05 * noise.noise(Vector((t * .8, z * .9, seed)))
                if v >= .999 and z1 > tp:
                    o = .03
                return Vector(on(s, face, t, max(.05, o), z))
            k.grid("clay", CLAY, f, 1, m)
            # the returns at a door or window: the clay has thickness
    for p, q, bo, tp in openings(s, face):
        for edge, sg in ((p, -1), (q, 1)):
            z1 = min(tp, H * .7)
            if z1 > bo:
                k.box("clay_in", tone(CLAY, .86), on(s, face, edge, .09, (bo + z1) / 2), (.1, .26, z1 - bo), (0, 0, 0 if face == "S" else math.pi / 2))


def tube(k, key, rgb, pts, rad, n=10, flat=1.0, wob=.0, seed=0.0):
    """a hand-rolled run of clay through these points: rad(i) thick, flat = how much lower than wide"""
    pts = [Vector(p) for p in pts]
    m = len(pts) - 1
    def f(u, v):
        i = min(int(v * m + 1e-6), m)
        d = (pts[min(i + 1, m)] - pts[max(i - 1, 0)]).normalized()
        side = d.cross(Vector((0, 0, 1)))
        side = side.normalized() if side.length > .1 else Vector((1, 0, 0))
        up = side.cross(d)
        a = u * math.tau
        r = rad(i) * (1 + wob * noise.noise(Vector((i * .4, math.cos(a), seed))))
        if v < 1e-6 or v > 1 - 1e-6:
            r *= .55
        return pts[i] + side * math.cos(a) * r + up * math.sin(a) * r * flat
    k.grid(key, rgb, f, n, m)


def lathe(k, key, rgb, x, y, prof, n=16, seed=0.0, wob=.05):
    """a round clay form from its outline [(radius, z)]"""
    m = len(prof) - 1
    def f(u, v):
        r, z = prof[min(int(v * m + 1e-6), m)]
        a = u * math.tau
        r *= 1 + wob * noise.noise(Vector((math.cos(a) * 1.4, math.sin(a) * 1.4 + z * .8, seed)))
        return Vector((x + math.cos(a) * r, y + math.sin(a) * r, z))
    k.grid(key, rgb, f, n, m)


def jar(k, rng, x, y, r=.3, rgb=(0.66, 0.38, 0.25)):
    k.blob("jar%d" % int(rgb[0] * 100), rgb, (x, y, r * 1.05), (r * 2, r * 2, r * 2.3), 1, .02, 10)
    k.rod("jar%d" % int(rgb[0] * 100), rgb, (x, y, r * 2.0), (x, y, r * 2.4), r * .5, r * .62, 10)
    k.rod("soot", (0.20, 0.15, 0.13), (x, y, r * 2.4), (x, y, r * 2.42), r * .5, n=10)


def desert_wall(b, k, s, rng):
    x0, y0, x1, y1 = s["w"]
    clay_sheet(k, rng, s, "S", rng.uniform(0, 99))
    clay_sheet(k, rng, s, "W", rng.uniform(0, 99))
    # rounded buttresses at the corners and along the long walls
    for x, y in ((x0, y0), (x1, y0), (x0, y1)):
        top = s["h"] * .9
        lathe(k, "clay", CLAY, x + (.12 if x < 0 else -.12), y + .12,
              [(.86 - .4 * (i / 10) ** .8, top * i / 10) for i in range(11)] + ([(.3, top + .16), (.02, top + .22)] if "gable" in s else [(.44, s["h"] + .75), (.36, s["h"] + 1.2), (.02, s["h"] + 1.32)]), 16, x)
    # beam ends of pale wood through the clay, over the windows
    for face in "SW":
        a, e = span(s, face)
        t = a + .9
        z = s["h"] * .8 if s["h"] < 5 else s["h"] * .5
        while t < e - .7:
            if not any(p - .1 < t < q + .1 and bo < z + .1 and tp > z - .1 for p, q, bo, tp in openings(s, face)):
                k.rod("pole", POLE, on(s, face, t, -.05, z), on(s, face, t, .55, z), .085, n=7)
            t += 1.15
        yaw = 0 if face == "S" else math.pi / 2
        # deep window surrounds with a carved lattice half drawn over the glass, a hood against the noon sun
        for x, z, w, h in s[face]:
            if z - h / 2 > 2.6 and h < .9:
                continue
            for q in (-1, 1):
                k.box("clay_l", tone(CLAY, 1.1), on(s, face, x + q * (w / 2 + .13), .2, z), (.2, .3, h + .3), (0, 0, yaw))
            k.box("clay_l", tone(CLAY, 1.1), on(s, face, x, .28, z + h / 2 + .2), (w + .7, .5, .18), (0, 0, yaw))
            k.box("clay_l", tone(CLAY, 1.1), on(s, face, x, .22, z - h / 2 - .16), (w + .5, .36, .16), (0, 0, yaw))
            n = int(w / .2)
            for i in range(n // 2 + 1):
                k.box("lattice", tone(POLE, 1.15), on(s, face, x - w / 2 + (i + .5) * w / n, .17, z), (.06, .05, h), (0, 0, yaw))
            for i in range(4):
                k.box("lattice", tone(POLE, 1.15), on(s, face, x - w / 4, .185, z + (i - 1.5) * h / 4), (w / 2, .04, .055), (0, 0, yaw))
    # glazed tiles round the way in
    if s["door"]:
        d = s["door"][s.get("main", 0)]
        for q in (-1, 1):
            for i in range(int((d[2] + .5) / .27)):
                c = (("tile_t", TEAL), ("tile_o", OAT), ("tile_i", INDIGO))[(i + (q > 0)) % 3]
                k.box(c[0], c[1], (d[0] + q * (d[1] / 2 + .3), y0 - .36, .16 + i * .27), (.24, .1, .24))
        n = int((d[1] + .6) / .27)
        for i in range(n + 1):
            c = (("tile_t", TEAL), ("tile_o", OAT), ("tile_i", INDIGO))[i % 3]
            k.box(c[0], c[1], (d[0] - (d[1] + .6) / 2 + i * (d[1] + .6) / n, y0 - .36, d[2] + .3), (.24, .1, .24))
    if s.get("feet") is False:
        return
    # sand blown up against the walls, deepest in the west corner
    for face in "SW":
        a, e = span(s, face)
        op = [(p - .5, q + .5) for p, q, bo, _ in openings(s, face) if bo < .3]
        seed = rng.uniform(0, 99)
        def f(u, v, face=face, a=a, e=e, op=op, seed=seed):
            t = a - .9 + (e - a + 1.5) * u
            hh = .34 + .42 * noise.noise(Vector((t * .45, seed, 0))) + (.45 * math.exp(-(t - a) * .7) if face == "S" else .4 * math.exp(-(t - a) * .6))
            for p, q in op:
                hh *= min(1, max(0, max(p - t, t - q) / 1.0))
            hh = max(0, min(hh, 1.0)) * min(1, u * 9, (1 - u) * 9)
            return Vector(on(s, face, t, .12 + v * (.35 + hh * 2.0), hh * (1 - v) ** 1.6 + .015))
        k.grid("sand", SANDC, f, 60, 6)
    xs = [x1 - .7, x1 - 1.4, x1 - .95]
    if not any(p < x1 - .4 and q > x1 - 1.8 and bo < .4 for p, q, bo, _ in openings(s, "S")):
        jar(k, rng, xs[0], y0 - .85, .36)
        jar(k, rng, xs[1], y0 - .95, .27, (0.74, 0.50, 0.34))
        jar(k, rng, xs[2], y0 - 1.45, .2, TEAL)


def wind_catcher(b, k, rng, x, y, z, h=3.2, w=1.7):
    """the tower that turns the wind down into the house"""
    lathe(k, "clay", CLAY, x, y, [(w * (.8 - .13 * i / 8), z - .1 + h * .56 * i / 8) for i in range(9)], 4 * 5, x, .02)
    k.box("clay", CLAY, (x, y, z + h * .27), (w * 1.02, w * 1.02, h * .58))
    zz = z + h * .55
    k.box("clay_l", tone(CLAY, 1.08), (x, y, zz + .06), (w * 1.12, w * 1.12, .16))
    k.box("shadow", (0.17, 0.13, 0.12), (x, y, zz + h * .2), (w * .72, w * .72, h * .36))
    for i in range(4):
        t = (i - 1.5) * w * .29
        k.box("clay_l", tone(CLAY, 1.05), (x + t, y - w * .43, zz + h * .2), (.14, .16, h * .36))
        k.box("clay_l", tone(CLAY, 1.05), (x - w * .43, y + t, zz + h * .2), (.16, .14, h * .36))
    k.box("clay_l", tone(CLAY, 1.08), (x, y, zz + h * .4), (w * 1.16, w * 1.16, .22))
    k.blob("clay", CLAY, (x, y, zz + h * .43), (w * 1.0, w * 1.0, .55), 3, .03, 12)
    for q in (-1, 1):
        k.rod("pole", POLE, (x - w * .8, y + q * w * .28, zz - .35), (x + w * .8, y + q * w * .28, zz - .35), .07, n=6)


def cloth(k, key, rgb, p00, p10, p11, p01, sag=.35, seed=0.0):
    """a sheet hung by its corners"""
    a, b_, c, d = (Vector(p) for p in (p00, p10, p11, p01))
    def f(u, v):
        q = a * (1 - u) * (1 - v) + b_ * u * (1 - v) + c * u * v + d * (1 - u) * v
        q.z -= sag * 4 * (u * (1 - u) + v * (1 - v)) * .5
        q.z += .05 * noise.noise(Vector((u * 5, v * 5, seed)))
        return q
    k.grid(key, rgb, f, 14, 10)


def reeds(k, rng, x0, x1, ya, yb, za, zb):
    """a mat of reeds laid over poles, its ends uneven"""
    t = x0
    while t < x1:
        key, c = shades(rng, "reed", REED, (.72, .86, .98, 1.1))
        e = rng.uniform(-.16, .12)
        if rng.random() > .05:
            k.rod(key, c, (t, ya, za), (t + rng.uniform(-.04, .04), yb - e, zb), .055, .045, 5)
        t += .1


def desert_roof(b, k, s, rng):
    x0, y0, x1, y1 = s["w"]
    if "gable" in s:
        rz, ez, hx, hy = s["gable"]
        ym = (y0 + y1) / 2
        # reed thatch in bundles over the old sheets, tied down, a rolled clay ridge and gable edges
        for q in (-1, 1):
            down = Vector((0, q * hy, ez - rz)).normalized()
            n0 = Vector((0, q * (rz - ez), hy)).normalized()
            p0 = Vector((x0 - .55, ym, rz + .06))
            sl = math.hypot(hy, rz - ez) + .3
            shingles(k, rng, p0, Vector((1, 0, 0)), down, x1 - x0 + 1.1, sl, n0, .12, "reed", REED, .72, (.14, .3), .28)
            for v in (.36, .78):
                a = p0 + down * sl * v + n0 * .24
                k.rod("pole", POLE, a, a + Vector((x1 - x0 + 1.1, 0, 0)), .05, n=6)
            for x in (x0 - .5, x1 + .5):
                a = Vector((x, ym, rz + .12))
                tube(k, "clay", CLAY, [a + down * sl * i / 14 for i in range(15)], lambda i: .3, 10, .7, .12, x + q)
        tube(k, "clay_l", tone(CLAY, 1.08), [(x0 - .7 + (x1 - x0 + 1.4) * i / 30, ym, rz + .2) for i in range(31)], lambda i: .38, 10, .75, .14, 7)
        wind_catcher(b, k, rng, x1 - 1.9, ym - .2, ez + .5, 3.9)
        return
    H = s["h"] + .3
    # a parapet built up by hand: thick, wavy, higher at the corners
    def crest(t, L):
        c = min(t, L - t)
        return .55 + .5 * math.exp(-c * 1.3) + .16 * noise.noise(Vector((t * .5, L, 1)))
    for (ax, ay), (bx, by) in (((x0, y0), (x1, y0)), ((x0, y0), (x0, y1)), ((x0, y1), (x1, y1)), ((x1, y0), (x1, y1))):
        L = math.hypot(bx - ax, by - ay)
        n = int(L / .3)
        d = Vector((bx - ax, by - ay, 0)).normalized()
        side = Vector((d.y, -d.x, 0))
        prof = [(.34, -.5), (.33, 0), (.27, .6), (.2, .92), (0, 1.0), (-.2, .92), (-.27, .6), (-.33, 0)]      # half width, share of the height
        def f(u, v, ax=ax, ay=ay, L=L, d=d, side=side):
            w, zz = prof[min(int(u * 7 + 1e-6), 7)]
            t = v * L
            q = Vector((ax, ay, 0)) + d * t + side * w * (1 + .12 * noise.noise(Vector((t * .7, w * 3, L))))
            q.z = H - .1 + (zz * (crest(t, L) + .18) if zz > 0 else zz)
            return q
        k.grid("clay", CLAY, f, 7, n)
    # packed earth over the old roof, sand lying along its edges, a drain line down the middle
    def fl(u, v):
        x, y = x0 + (x1 - x0) * u, y0 + (y1 - y0) * v
        c = min(x - x0, x1 - x, y - y0, y1 - y)
        return Vector((x, y, H + .1 + .34 * math.exp(-c * 1.7) + .05 * noise.noise(Vector((x * .5, y * .5, 2)))))
    k.grid("roof_c", tone(CLAY, .9), fl, 40, 30)
    # spouts
    for x in (x0 + 2.0, x1 - 2.2):
        k.rod("jar66", (0.66, 0.38, 0.25), (x, y0 - .2, H + .08), (x, y0 - 1.0, H - .06), .11, n=8)
    if s.get("small"):
        if s["h"] > 6:
            for q in (-1, 1):
                k.rod("pole", POLE, (x0 + .7, q * 1.6, H), (x0 + .7, q * 1.6, H + 2.5), .07, .05, 7)
                k.rod("pole", POLE, (x1 - .7, q * 1.6, H), (x1 - .7, q * 1.6, H + 2.5), .07, .05, 7)
            reeds(k, rng, x0 + .1, x1 - .1, 2.3, -2.3, H + 2.62, H + 2.4)
        return
    left = rng.random() < .5 or s.get("terrace", False)
    if s.get("terrace"):
        jar(k, rng, x1 - .9, y0 + 1.0, .3)
        jar(k, rng, x1 - 1.6, y0 + .9, .22, (0.74, 0.50, 0.34))
        cloth(k, "cl_y", OCHRE_C, (x0 + 2.2, y0 + .5, H + 2.2), (x0 + 6.0, y0 + .5, H + 2.0), (x0 + 6.0, y0 + 3.0, H + 2.5), (x0 + 2.2, y0 + 3.0, H + 2.4), .3, 5)
        for x, y in ((x0 + 2.2, y0 + .6), (x0 + 6.0, y0 + .6), (x0 + 2.2, y0 + 3.0)):
            k.rod("pole", POLE, (x, y, H), (x, y, H + 2.4), .07, .06, 7)
        wind_catcher(b, k, rng, x0 + 1.8, y1 - 1.8, H, 3.6, 1.7)
        return
    wind_catcher(b, k, rng, x0 + 2.0 if left else x1 - 2.0, y1 - min(1.9, (y1 - y0) * .5), H, rng.uniform(3.3, 4.3) if s["h"] < 5 else 3.0, rng.uniform(1.6, 2.0))
    # life on the roof: a shaded corner, rugs, jars
    px0, px1, py0, py1 = x0 + 1.0, min(x0 + 5.4, x1 - 4.2), y1 - min(4.6, (y1 - y0) - 1.6), y1 - .9
    if left:
        px0, px1 = x1 - (px1 - x0), x1 - (px0 - x0)
    ck, cc = rng.choice((("cl_m", MADDER), ("cl_y", OCHRE_C), ("cl_i", INDIGO), ("cl_o", OAT)))
    for x, y in ((px0, py0), (px1, py0), (px0, py1), (px1, py1)):
        k.rod("pole", POLE, (x, y, H), (x + rng.uniform(-.08, .08), y, H + 2.3), .075, .06, 7)
    cloth(k, ck, cc, (px0 - .2, py0 - .2, H + 2.25), (px1 + .2, py0 - .2, H + 2.1), (px1 + .2, py1 + .2, H + 2.35), (px0 - .2, py1 + .2, H + 2.3), .3, 5)
    k.box("cl_o", OAT, ((px0 + px1) / 2, (py0 + py1) / 2, H + .2), (2.6, 1.7, .03), (0, 0, .1))
    k.box("cl_i", INDIGO, ((px0 + px1) / 2, (py0 + py1) / 2, H + .225), (2.1, 1.2, .03), (0, 0, .1))


def desert_front(b, k, s, rng):
    y0 = s["w"][1]
    d = s["door"][s.get("main", 0)]
    big = d[1] > 3
    wide = max(3.6, d[1] + 1.5)
    x = d[0]
    out = 2.7
    z = 2.85 if not big else 3.7
    if "porch" in s and s["porch"][2] > 1:
        x = (s["porch"][0] + s["porch"][1]) / 2
        wide = max(wide, s["porch"][1] - s["porch"][0] + .7)
        out = s["porch"][2] + 1.0
        z = s["porch"][3] + .25
    x0, x1 = x - wide / 2, x + wide / 2
    for q in (x0, x1) if not (wide > 5 and not big) else (x0, x, x1):
        if abs(q - d[0]) < d[1] * .5 + .2:
            continue
        # crooked poles in clay feet
        m = (q + rng.uniform(-.12, .12), y0 - out, z * .55)
        k.rod("pole", POLE, (q, y0 - out, 0), m, .11, .09, 7)
        k.rod("pole", POLE, m, (q, y0 - out, z + .12), .09, .075, 7)
        k.blob("clay", CLAY, (q, y0 - out, .16), (.66, .66, .56), q, .06, 10)
        k.rod("pole", POLE, (q, y0 - out - .35, z), (q, y0 + .1, z + .3), .07, n=6)
    k.rod("pole", POLE, (x0 - .4, y0 - out, z - .02), (x1 + .4, y0 - out, z - .02), .085, n=7)
    k.rod("pole", POLE, (x0 - .4, y0 - out * .5, z + .14), (x1 + .4, y0 - out * .5, z + .14), .07, n=7)
    reeds(k, rng, x0 - .3, x1 + .3, y0 + .05, y0 - out - .35, z + .4, z + .08)
    # hangings at the west side, where the evening sun comes in low
    ck, cc = rng.choice((("cl_m", MADDER), ("cl_y", OCHRE_C), ("cl_i", INDIGO)))
    cloth(k, ck, cc, (x0 - .02, y0 - out + .1, z - .05), (x0 - .02, y0 - out * .5, z + .08), (x0 - .1, y0 - out * .5, .95), (x0 - .1, y0 - out + .1, .8), .02, 1)
    lantern(b, k, x1 - .5, y0 - out - .12, z - .42, (1.0, 0.66, 0.30))
    if not big:
        lantern(b, k, x0 + .8, y0 - out - .12, z - .52, (1.0, 0.66, 0.30))
        # a clay bench by the wall, cushions on it
        bx = x1 + .9 if not any(p < x1 + 2.0 and q > x1 - .1 and bo < .9 for p, q, bo, _ in openings(s, "S")) else x1 - .75
        for i in range(6):
            k.blob("clay", CLAY, (bx - .75 + i * .3, y0 - .62, .24), (.6, .8, .56), i, .03, 9)
        k.box("cl_i", INDIGO, (bx - .3, y0 - .66, .54), (.6, .5, .12))
        k.box("cl_o", OAT, (bx + .4, y0 - .66, .54), (.5, .5, .12))


# ------------------------------------------------------------------ log: whole trunks and living turf (cold woods)
TURF = (0.40, 0.46, 0.22)


def log_wall(b, k, s, rng):
    x0, y0, x1, y1 = s["w"]
    d, z, row = .36, .5, 0
    while z < s["h"] - .1:
        for face in "SW":
            a, e = span(s, face)
            lap = .45 if row % 2 == (face == "S") else .1       # the ends cross at the corners, one over the other
            cuts = sorted((p, q) for p, q, bo, tp in openings(s, face) if bo < z + d * .4 and tp > z - d * .4)
            t, runs = a - lap, []
            for p, q in cuts:
                if p > t:
                    runs.append((t, p))
                t = max(t, q)
            if t < e + lap:
                runs.append((t, e + lap))
            for p, q in runs:
                key, c = shades(rng, "trunk", (0.50, 0.37, 0.25), (.8, .92, 1.0, 1.1))
                k.rod(key, c, on(s, face, p, .1, z), on(s, face, q, .1, z), d * .52, d * .47, 10)
                for t2 in (p, q):
                    if t2 < a or t2 > e:
                        w = -.02 if t2 < a else .02
                        k.rod("end1", (0.72, 0.57, 0.38), on(s, face, t2, .1, z), on(s, face, t2 + w, .1, z), d * .42, n=10)
        z += d * .94
        row += 1
    for face in "SW":
        a, e = span(s, face)
        t = a - .2
        while t < e + .2 and s.get("feet") is not False:      # a dry stone sill the trunks lie on
            w = rng.uniform(.5, 1.0)
            if not any(p < t + w and q > t for p, q, bo, _ in openings(s, face) if bo < .3):
                key, c = shades(rng, "stone", STONE, (.78, .92, 1.03, 1.16))
                k.blob(key, c, on(s, face, t + w / 2, .12, .18), (w * 1.1, .6, .5) if face == "S" else (.6, w * 1.1, .5), rng.random() * 99)
            t += w
        yaw = 0 if face == "S" else math.pi / 2
        for x, z, w, h in s[face]:
            if z - h / 2 > 2.6 and h < .9:
                continue
            for zz, ww, hh in ((z + h / 2 + .12, w + .5, .2), (z - h / 2 - .13, w + .5, .16)):
                k.box("paint", (0.62, 0.26, 0.17), on(s, face, x, .3, zz), (ww, .14, hh), (0, 0, yaw))
            for q in (-1, 1):
                k.box("paint", (0.62, 0.26, 0.17), on(s, face, x + q * (w / 2 + .12), .3, z), (.2, .14, h + .3), (0, 0, yaw))
    for i in range(0 if s.get("feet") is False else 6):
        face = "SW"[i % 2]
        a, e = span(s, face)
        t = rng.uniform(a, e)
        if any(p - .4 < t < q + .4 and bo < .3 for p, q, bo, _ in openings(s, face)):
            continue
        p = on(s, face, t, .7, 0)
        fern(k, rng, p[0], p[1], 0, rng.uniform(.4, .65))


def turf_slope(k, rng, p0, A, down, n0, length, slope):
    def f(u, v):
        q = p0 + A * u * length + down * v * slope
        t = min(u * length, (1 - u) * length, (1 - v) * slope + .15)
        return q + n0 * (.08 + .3 * min(1, t * 2.2) + .1 * noise.noise(q * .8) + .06 * noise.noise(q * 2.5))
    k.grid("turf", TURF, f, int(length / .35), int(slope / .35))
    for nm, c, th in (("turf_d", tone(TURF, .82), .12), ("turf_y", (0.52, 0.48, 0.25), .3)):          # damp and sunburnt patches
        k.patch(nm, c, lambda u, v: f(u, v) + n0 * .03, lambda u, v: noise.noise(f(u, v) * .75 + Vector((th * 50, 0, 0))) - th, int(length / .22), int(slope / .22))
    for i in range(int(length * slope * 8)):
        u, v = rng.random(), rng.random()
        q = f(u, v)
        g = noise.noise(q * .55)
        key, c = shades(rng, "grass", (0.44, 0.50, 0.23) if g > -.1 else (0.56, 0.51, 0.27), (.75, .92, 1.08, 1.25))
        key = key + ("a" if g > -.1 else "b")
        top = q + Vector((rng.gauss(0, .1), rng.gauss(0, .1), rng.uniform(.18, .46)))
        k.rod(key, c, q - n0 * .05, top, .06, .012, 3)
    for i in range(int(length * slope * .22)):              # small flowers, in drifts
        u, v = rng.gauss(.3 + .4 * (i % 2), .14), rng.gauss(.55, .2)
        if 0 < u < 1 and 0 < v < 1:
            k.blob(*rng.choice((("fl_w", (0.90, 0.88, 0.78)), ("fl_y", (0.88, 0.70, 0.26)))), f(u, v) + n0 * .22, (.16, .16, .14), i, n=5)


def log_roof(b, k, s, rng):
    x0, y0, x1, y1 = s["w"]
    ym, half = (y0 + y1) / 2, (y1 - y0) / 2
    if "gable" in s:
        rz, ez, hx, hy = s["gable"]
        z0, z1, h2 = ez - .12, rz + .3, hy + .3
    else:
        z0, z1, h2 = s["h"] + .16, s["h"] + .5 + half * .5, half + .75
    A = Vector((1, 0, 0))
    for q in (-1, 1):
        sl = math.hypot(h2, z1 - z0)
        down = Vector((0, q * h2, z0 - z1)).normalized()
        n0 = Vector((0, q * (z1 - z0), h2)).normalized()
        p0 = Vector((x0 - .7, ym, z1))
        turf_slope(k, rng, p0, A, down, n0, x1 - x0 + 1.4, sl)
        k.rod("log", tone(LOG, 1.15), p0 + down * (sl + .05) + n0 * .1 - A * .25, p0 + down * (sl + .05) + n0 * .1 + A * (x1 - x0 + 1.65), .17, n=9)     # the log that holds the turf
        k.grid("under", tone(LOG, .8), lambda u, v: p0 + A * u * (x1 - x0 + 1.4) + down * v * sl, 1, 1, False)
        for x in (x0 - .66, x1 + .66):
            a = Vector((x, ym, z1))
            k.box("barge", tone(BOARD, 1.0), a + down * (sl / 2 - .3) + n0 * .1, (.14, sl + 1.0, .36), frame(A, down, n0))
    wall_tri(k, rng, x0 - .16, y0, y1, s["h"] - .05, z1 - .2)
    cx = x1 - 2.6 if not s["door"] or s["door"][s.get("main", 0)][0] < 0 else x0 + 2.6
    stone_stack(k, rng, cx, ym - half * .2, z0, z1 + 1.1, 1.15)


# ------------------------------------------------------------------ stone: dry-laid walls, slate, snow in the hollows (highland)
GREY = (0.52, 0.52, 0.53)
SNOW = (0.90, 0.93, 0.98)


def grey_stone(rng, z):
    return shades(rng, "grey", GREY if rng.random() < .8 else (0.56, 0.50, 0.42), (.72, .84, .95, 1.05, 1.16))


def stone_wall(b, k, s, rng, pick=grey_stone, tall=(.26, .44), wide=(.45, 1.25), lintel=tone(GREY, 1.15), shut=(0.66, 0.44, 0.20), foot=("snow", SNOW)):
    """a wall laid stone by stone round its openings. pick(rng, z) -> the next stone's colour"""
    x0, y0, x1, y1 = s["w"]
    for face in "SW":
        a, e = span(s, face)
        yaw = 0 if face == "S" else math.pi / 2
        z = 0.0
        while z < s["h"] - .06:
            h = min(rng.uniform(*tall) * (1.25 if z < 1 else 1), s["h"] - z)
            t = a - .15 - rng.uniform(0, .5)
            while t < e + .12:
                w = rng.uniform(*wide)
                p, q = max(t, a - .15), min(t + w, e + .1)
                for c0, c1, bo, tp in openings(s, face):
                    if bo < z + h * .6 and tp > z + h * .4:
                        if c0 <= p and c1 >= q:
                            q = p
                        elif c0 < q and c1 >= q:
                            q = c0
                        elif c1 > p and c0 <= p:
                            p = c1
                        elif c0 > p and c1 < q:
                            q = c0
                if q - p > .1:
                    key, c = pick(rng, z)
                    o = .1 + .16 * (1 - z / s["h"]) + rng.uniform(0, .05)
                    k.box(key, c, on(s, face, (p + q) / 2, o - .1, z + h / 2), (q - p - .04, .34, h - .04), (0, 0, yaw), .025, rng)
                t += w
            z += h
        for x, z, w, h in s[face]:
            if z - h / 2 > 2.6 and h < .9:
                continue
            k.box("lintel", lintel, on(s, face, x, .2, z + h / 2 + .2), (w + .7, .36, .26), (0, 0, yaw))
            k.box("lintel", lintel, on(s, face, x, .24, z - h / 2 - .16), (w + .4, .4, .14), (0, 0, yaw))
            for q in (-1, 1):
                k.box("shut_o", shut, on(s, face, x + q * (w / 2 + .28), .3, z), (.4, .07, h + .06), (0, 0, yaw))
        op = [(p - .5, q + .5) for p, q, bo, _ in openings(s, face) if bo < .3]
        seed = rng.uniform(0, 99)
        if s.get("feet") is False:
            continue
        def f(u, v, face=face, a=a, e=e, op=op, seed=seed):       # snow (or sand, or grit) against the feet
            t = a - .6 + (e - a + 1.2) * u
            hh = .2 + .5 * noise.noise(Vector((t * .5, seed, 0))) + .4 * math.exp(-(t - a) * .8)
            for p, q in op:
                hh *= min(1, max(0, max(p - t, t - q)))
            hh = max(0, min(hh, .9)) * min(1, u * 9, (1 - u) * 9)
            return Vector(on(s, face, t, .2 + v * (.3 + hh * 1.7), hh * (1 - v) ** 1.5 + .015))
        k.grid(*foot, f, 60, 6)


def stone_front(b, k, s, rng):
    global MOSS, SHINGLE
    keep = MOSS, SHINGLE
    MOSS, SHINGLE = SNOW, (0.33, 0.36, 0.42)
    forest_front(b, k, s, rng)
    MOSS, SHINGLE = keep


def stone_roof(b, k, s, rng):
    x0, y0, x1, y1 = s["w"]
    ym, half = (y0 + y1) / 2, (y1 - y0) / 2
    if "gable" in s:
        rz, ez, hx, hy = s["gable"]
        z0, z1, h2 = ez - .12, rz + .7, hy + .1
    else:
        z0, z1, h2 = s["h"] + .1, s["h"] + .5 + half * .85, half + .5
    A = Vector((1, 0, 0))
    sl = math.hypot(h2, z1 - z0)
    for q in (-1, 1):
        down = Vector((0, q * h2, z0 - z1)).normalized()
        n0 = Vector((0, q * (z1 - z0), h2)).normalized()
        p0 = Vector((x0 - .1, ym, z1))
        shingles(k, rng, p0, A, down, x1 - x0 + .2, sl, n0, .08, "slate", (0.33, 0.36, 0.42), .5, (.4, .8), .06)
        seed = rng.uniform(0, 99)
        W = x1 - x0 + .2
        nu, nv = int(W / .2), int(sl / .2)
        def deep(u, v):                                       # snow lies in drifts, thick along the eaves and the ridge
            q = Vector((u * W * .3, v * sl * .42, seed))
            return noise.noise(q) + .35 * noise.noise(q * 2.7) + .75 * (v - .62) + .5 * math.exp(-v * sl * 2.2) + .45 * math.exp(-(1 - v) * sl * 1.6) - .12
        k.patch("snow", SNOW, lambda u, v: p0 + A * u * W + down * v * (sl + .12) + n0 * (.09 + .34 * min(1, max(0, deep(u, v)) * 2.2)), deep, nu, nv)
    # crow steps: the gable walls stand up past the slates
    for x in (x0 - .12, x1 + .12):
        n = int(h2 * 2 / .75)
        for i in range(n):
            y = ym - h2 + (i + .5) * 2 * h2 / n
            top = z0 + (1 - abs(y - ym) / h2) * (z1 - z0) + .55
            lo = s["h"] - .1
            zz = lo
            while zz < top - .05:
                h = min(.36, top - zz)
                key, c = shades(rng, "grey", GREY, (.8, .92, 1.02, 1.12))
                k.box(key, c, (x, y, zz + h / 2), (.5, 2 * h2 / n - .03, h - .04), (0, 0, 0), .02, rng)
                zz += h
            k.blob("snow", SNOW, (x, y, top + .02), (.62, 2 * h2 / n, .22), i, .1, 8)
        stone_stack(k, rng, x + (.35 if x < 0 else -.35), ym, z1 + .1, z1 + 1.5, .95) if x > 0 or s["h"] > 4 else None


# ------------------------------------------------------------------ round houses, in every material
def ring(r, a, z, out=0.0):
    return (math.cos(a) * (r + out), math.sin(a) * (r + out), z)


def round_open(s, a, w=0.0):
    """is this angle taken by the door or a window? "d", "w" or """""
    r = s["round"]
    if abs(((a + math.pi / 2 + math.pi) % math.tau) - math.pi) < (s["door"][0][1] / 2 + .2 + w) / r:
        return "d"
    for d in s["win"]:
        if abs(((a - math.radians(d) + math.pi) % math.tau) - math.pi) < (.75 + w) / r:
            return "w"
    return ""


def round_strips(k, s, rng, name, rgb, wide, out, top=0.0, z0=.3, ks=(.76, .88, .97, 1.08, 1.18)):
    r, h, a = s["round"], s["h"], -math.pi
    while a < math.pi:
        w = rng.uniform(*wide)
        o = round_open(s, a + w / r / 2, w / 2)
        for lo, hi in ({"d": ((2.5, h),), "w": ((z0, 1.05), (2.25, h)), "": ((z0, h),)}[o]):
            key, c = shades(rng, name, rgb, ks)
            m = ring(r, a + w / r / 2, (lo + hi + top) / 2, out)
            k.box(key, c, m, (.09, w - .04, hi + top - lo), (0, 0, a + w / r / 2))
        a += w / r


def round_courses(k, s, rng, name, rgb, wide, tall, out0, out1, ks):
    r, h, z = s["round"], s["h"], 0.0
    while z < h:
        dz = min(rng.uniform(*tall), h - z + .01)
        a = -math.pi + rng.uniform(0, .1)
        while a < math.pi:
            w = rng.uniform(*wide)
            o = round_open(s, a + w / r / 2, w / 2 - .1)
            if not (o == "d" and z < 2.4) and not (o == "w" and 1.0 < z + dz / 2 < 2.25):
                key, c = shades(rng, name, rgb, ks)
                k.box(key, c, ring(r, a + w / r / 2, z + dz / 2, out0 + (out1 - out0) * z / h), (.34, w - .04, dz - .04), (0, 0, a + w / r / 2), .025, rng)
            a += w / r
        z += dz


def round_clay(k, s, rgb, seed):
    r, h = s["round"], s["h"]
    n, m = 96, 12
    for i in range(n):
        a0, a1 = i / n * math.tau, (i + 1) / n * math.tau
        o = round_open(s, (a0 + a1) / 2)
        for lo, hi in ({"d": ((2.5, h + .3),), "w": ((0, 1.05), (2.25, h + .3)), "": ((0, h + .3),)}[o]):
            def f(u, v):
                a, z = a0 + (a1 - a0) * u, lo + (hi - lo) * v
                return Vector(ring(r, a, z, .1 + .45 * math.exp(-z * 1.2) + .06 * noise.noise(Vector((math.cos(a) * 3, math.sin(a) * 3, z + seed)))))
            k.grid("clay", rgb, f, 1, m)


def round_feet(k, s, rng, what):
    r = s["round"]
    if what in ("sand", "snow"):
        def f(u, v):
            a = u * math.tau
            hh = .3 + .4 * noise.noise(Vector((math.cos(a) * 1.4, math.sin(a) * 1.4, 3))) + .3 * max(0, math.cos(a + 2.6))
            if round_open(s, a, .3) == "d":
                hh = 0
            return Vector(ring(r, a, max(0, hh) * (1 - v) ** 1.6 + .015, .15 + v * (.4 + max(0, hh) * 2)))
        k.grid(what, SANDC if what == "sand" else SNOW, f, 72, 6)
        return
    a = -math.pi
    while a < math.pi:
        w = rng.uniform(.5, 1.0)
        if round_open(s, a + w / r / 2, .3) != "d":
            key, c = shades(rng, "stone", STONE, (.78, .92, 1.03, 1.16))
            p = ring(r, a + w / r / 2, .24, .14)
            k.blob(key, c, p, (w, w, .62), rng.random() * 99)
            if rng.random() < .3:
                q = ring(r, a, 0, rng.uniform(.6, .9))
                fern(k, rng, q[0], q[1], 0, rng.uniform(.4, .7))
        a += w / r


def round_windows(k, s, rgb, name):
    r = s["round"]
    for d in s["win"]:
        a = math.radians(d)
        for dz in (-.62, .62):
            k.box(name, rgb, ring(r, a, 1.65 + dz, .17), (.24, 1.75, .17), (0, 0, a))
        for q in (-1, 1):
            k.box(name, rgb, ring(r, a + q * .76 / r, 1.65, .16), (.2, .17, 1.3), (0, 0, a))


def cone_roof(k, rng, r, z0, z1, name, rgb, step, wide, thick, rag, ks=(.74, .86, .96, 1.06, 1.22)):
    sl = math.hypot(r, z1 - z0)
    rows = int(sl / step)
    for j in range(rows, -1, -1):
        d = j * step + step * .5
        rr = d / sl * r
        a = rng.uniform(0, 1)
        end = a + math.tau
        while a < end:
            w = rng.uniform(*wide)
            da = min(w / max(rr, .2), 1.0)
            key, c = shades(rng, name, rgb, ks)
            out = Vector((math.cos(a + da / 2), math.sin(a + da / 2), 0))
            down = (out * r + Vector((0, 0, z0 - z1))).normalized()
            n0 = (out * (z1 - z0) + Vector((0, 0, r))).normalized()
            l = step * 1.4 + rng.uniform(-.03, rag)
            k.box(key, c, Vector((0, 0, z1)) + down * (d + l * .1) + n0 * (.04 + rng.uniform(0, .02)), (min(w, da * (rr + step)) - .02, l, thick), frame(n0.cross(down), down, n0))
            a += da


def rw_forest(b, k, s, rng):
    round_strips(k, s, rng, "board", BOARD, (.26, .48), .08)
    round_feet(k, s, rng, "stone")
    round_windows(k, s, LOG, "log")


def rr_forest(b, k, s, rng):
    r, h = s["round"] + .95, s["h"]
    cone_roof(k, rng, r, h + .05, h + 3.9, "shin", SHINGLE, .42, (.34, .62), .07, .07)
    for i in range(16):
        a, v = rng.uniform(-2.9, .3), rng.uniform(.45, .95)
        for j in range(5):
            q = Vector(((math.cos(a) * r * v + rng.gauss(0, .3)), math.sin(a) * r * v + rng.gauss(0, .3), 0))
            q.z = h + 3.9 - 3.85 * min(1, q.length / r) + .1
            k.blob(*shades(rng, "moss", MOSS, (.8, 1.0, 1.18)), q, (rng.uniform(.3, .7), rng.uniform(.3, .6), .18), i * 9 + j, n=6)
    lathe(k, "log1", tone(LOG, 1.1), 0, 0, [(.42, h + 3.6), (.34, h + 3.95), (.1, h + 4.2), (.05, h + 4.9), (.01, h + 5.0)], 9, 0, 0)
    stone_stack(k, rng, 1.7, 1.2, h + 1.9, h + 4.2, .85)


def rw_log(b, k, s, rng):
    round_strips(k, s, rng, "trunk", (0.50, 0.37, 0.25), (.3, .42), .1, .15)
    round_feet(k, s, rng, "stone")
    round_windows(k, s, (0.62, 0.26, 0.17), "paint")


def rr_log(b, k, s, rng):
    r, h = s["round"] + .8, s["h"]
    def f(u, v):
        a = u * math.tau
        q = Vector((math.cos(a) * r * v, math.sin(a) * r * v, h + .1 + 2.7 * (1 - v ** 2.1)))
        q.z += (.12 * noise.noise(q * .8) + .06 * noise.noise(q * 2.5)) * min(1, (1 - v) * 5 + .3)
        return q
    k.grid("turf", TURF, f, 60, 20)
    for nm, c, th in (("turf_d", tone(TURF, .82), .12), ("turf_y", (0.52, 0.48, 0.25), .3)):
        k.patch(nm, c, lambda u, v: f(u, v) + Vector((0, 0, .04)), lambda u, v: noise.noise(f(u, v) * .75 + Vector((th * 50, 0, 0))) - th, 110, 26)
    for i in range(560):
        q = f(rng.random(), rng.random() ** .5)
        g = noise.noise(q * .55) > -.1
        key, c = shades(rng, "grass", (0.44, 0.50, 0.23) if g else (0.56, 0.51, 0.27), (.75, .92, 1.08, 1.25))
        k.rod(key + "ab"[g], c, q, q + Vector((rng.gauss(0, .1), rng.gauss(0, .1), rng.uniform(.18, .46))), .06, .012, 3)
    for i in range(24):
        k.blob(*rng.choice((("fl_w", (0.90, 0.88, 0.78)), ("fl_y", (0.88, 0.70, 0.26)))), f(rng.gauss(.65, .1), rng.uniform(.3, .95)) + Vector((0, 0, .22)), (.16, .16, .14), i, n=5)
    for i in range(28):                                   # stones hold the turf at the eave
        a = i / 28 * math.tau
        k.blob(*shades(rng, "stone", STONE, (.78, .92, 1.03)), (math.cos(a) * r, math.sin(a) * r, h + .16), (.62, .62, .36), i)
    stone_stack(k, rng, .3, .2, h + 2.5, h + 3.9, 1.0)


def rw_desert(b, k, s, rng):
    round_clay(k, s, CLAY, rng.uniform(0, 9))
    round_windows(k, s, tone(CLAY, 1.1), "clay_l")
    round_feet(k, s, rng, "sand")
    for i in range(22):
        a = i / 22 * math.tau
        if round_open(s, a, .2) != "d":
            k.rod("pole", POLE, ring(s["round"], a, s["h"] - .25), ring(s["round"], a, s["h"] - .25, .5), .08, n=7)


def rr_desert(b, k, s, rng):
    r, h = s["round"] + .9, s["h"]
    cone_roof(k, rng, r, h + .1, h + 3.3, "reed", REED, .72, (.16, .34), .12, .3, (.72, .86, .98, 1.1))
    for v in (.45, .8):
        k.d.update({})
        tube(k, "pole", POLE, [ring(r * v, i / 48 * math.tau, h + .1 + 3.2 * (1 - v) + .2) for i in range(49)], lambda i: .055, 6)
    lathe(k, "clay_l", tone(CLAY, 1.08), 0, 0, [(.62, h + 2.85), (.5, h + 3.3), (.3, h + 3.6), (.34, h + 3.85), (.02, h + 4.05)], 12, 1, .05)


def rw_dune(b, k, s, rng):
    round_clay(k, s, WHITE, rng.uniform(0, 9))
    round_windows(k, s, tone(WHITE, 1.06), "white_l")
    round_feet(k, s, rng, "sand")


def rr_dune(b, k, s, rng):
    r, h = s["round"], s["h"]
    dome(k, 0, 0, h + .3, r * .93, r * .8, 2)
    tube(k, "white_l", tone(WHITE, 1.05), [ring(r + .02, i / 48 * math.tau, h + .32) for i in range(49)], lambda i: .26, 10)
    for i in range(8):                                   # little horns round the rim
        a = (i + .5) / 8 * math.tau
        lathe(k, "white_l", tone(WHITE, 1.05), *ring(r, a, 0)[:2], [(.3, h + .4), (.24, h + .85), (.02, h + 1.25)], 8, i, 0)


def rw_stone(b, k, s, rng):
    round_courses(k, s, rng, "grey", GREY, (.45, 1.0), (.26, .42), .16, .02, (.72, .84, .95, 1.05, 1.16))
    round_windows(k, s, tone(GREY, 1.15), "lintel")
    round_feet(k, s, rng, "snow")


def rr_stone(b, k, s, rng):
    r, h = s["round"] + .5, s["h"]
    cone_roof(k, rng, r, h, h + 4.2, "slate", (0.33, 0.36, 0.42), .46, (.36, .7), .08, .06)
    def f(u, v):
        a = u * math.tau
        return Vector((math.cos(a) * (r + .08) * v, math.sin(a) * (r + .08) * v, h + 4.2 * (1 - v) + .14 + .3 * min(1, max(0, g(u, v)) * 2)))
    def g(u, v):
        a = u * math.tau
        q = Vector((math.cos(a) * r * v, math.sin(a) * r * v, 0)) * .42
        return noise.noise(q + Vector((3, 1, 0))) + .3 * noise.noise(q * 2.7) + .9 * (v - .66) + .6 * math.exp(-v * r * 1.6)
    k.patch("snow", SNOW, f, g, 130, 28)
    stone_stack(k, rng, 1.8, 1.3, h + 1.8, h + 4.3, .9)


def round_front(fn):
    def go(b, k, s, rng):
        r = s["round"]
        fn(b, k, dict(s, w=(-r, -r + .12, r, r), S=[], W=[]), rng)
    return go


# ------------------------------------------------------------------ dune: whitewashed vaults and domes (open sand)
WHITE = (0.90, 0.86, 0.77)


def dune_wall(b, k, s, rng):
    global CLAY
    keep = CLAY
    CLAY = WHITE
    desert_wall(b, k, s, rng)
    CLAY = keep


def dome(k, x, y, z, r, h, seed=0, eye=True):
    prof = [(r * 1.04, z - .5), (r * 1.04, z)] + [(r * math.cos(i / 12 * math.pi / 2) ** .92, z + h * math.sin(i / 12 * math.pi / 2)) for i in range(13)]
    lathe(k, "white", WHITE, x, y, prof, 28, seed, .015)
    if eye:
        lathe(k, "white_l", tone(WHITE, 1.05), x, y, [(.34, z + h - .1), (.3, z + h + .34), (.02, z + h + .44)], 10, seed, 0)
        for i in range(6):
            a = i / 6 * math.tau
            k.blob("soot", (0.20, 0.17, 0.16), (x + math.cos(a) * r * .8, y + math.sin(a) * r * .8, z + h * .56), (.3, .3, .34), i, .02, 7)


def dune_roof(b, k, s, rng):
    x0, y0, x1, y1 = s["w"]
    ym, half = (y0 + y1) / 2, (y1 - y0) / 2
    L = x1 - x0
    zb = s["h"] + (.34 if "gable" not in s else .1)
    up = 1.0 if "gable" not in s else 1.0
    if "gable" in s:                       # (its own ridge is hidden under the vaults)
        zb = s["gable"][0] + .1
        for face in "SW":
            a, e = span(s, face)
            k.grid("white", WHITE, lambda u, v: Vector(on(s, face, a - .1 + (e - a + .2) * u, .75 - .55 * v if face == "S" else .5 - .3 * v, s["h"] - .5 + (zb - s["h"] + .5) * v)), 2, 2)
    # ledge all round
    for (ax, ay), (bx, by) in (((x0, y0), (x1, y0)), ((x0, y0), (x0, y1)), ((x0, y1), (x1, y1)), ((x1, y0), (x1, y1))):
        tube(k, "white_l", tone(WHITE, 1.05), [(ax + (bx - ax) * i / 20, ay + (by - ay) * i / 20, zb + .05) for i in range(21)], lambda i: .3, 10, 1.1, .06, ax + by)
    k.grid("roof_w", tone(WHITE, .9), lambda u, v: Vector((x0 + L * u, y0 + (y1 - y0) * v, zb + .08)), 2, 2, False)
    big = min(half * .93, L * .27)
    side = -1 if rng.random() < .5 else 1
    cx = (x0 + x1) / 2 + side * (L / 2 - big - .25)
    if half < 2:                             # a narrow house: one long row of little domes
        n = int(L / (half * 2.05))
        for i in range(n):
            dome(k, x0 + (i + .5) * L / n, ym, zb, min(half * .95, L / n * .49), half * .85 * up, i, i == n // 2)
    else:
        dome(k, cx, ym, zb, big, big * .82 * up, 1)
        a, e = (x0 + .15, cx - big - .15) if side > 0 else (cx + big + .15, x1 - .15)
        n = max(1, round((e - a) / 3.0))      # beside it barrel vaults running front to back
        w = (e - a) / n
        for i in range(n):
            xm, r = a + (i + .5) * w, w * .49
            def f(u, v, xm=xm, r=r):
                t = u * math.pi
                return Vector((xm - math.cos(t) * r, y0 + .1 + (y1 - y0 - .2) * v, zb + .02 + math.sin(t) ** .9 * r * .95 * up))
            k.grid("white", WHITE, f, 16, 8)
            for y in (y0 + .1, y1 - .1):
                k.grid("white_d", tone(WHITE, .9), lambda u, v, xm=xm, r=r, y=y: Vector((xm - math.cos(u * math.pi) * r * v, y, zb + math.sin(u * math.pi) ** .9 * r * .95 * up * v)), 16, 3, False)
            k.box("tile_t", TEAL, (xm, y0 + .04, zb + r * .42), (.6, .1, .6), (0, math.pi / 4, 0))
            k.box("soot", (0.20, 0.17, 0.16), (xm, y0 + .0, zb + r * .42), (.36, .1, .36), (0, math.pi / 4, 0))


# ------------------------------------------------------------------ scrap: old hull plates and roofing sheets (salvage towns)
PLATES = (("p_rust", (0.50, 0.30, 0.20)), ("p_teal", (0.30, 0.46, 0.45)), ("p_bare", (0.60, 0.58, 0.54)), ("p_cream", (0.70, 0.63, 0.49)),
          ("p_red", (0.56, 0.24, 0.18)), ("p_dark", (0.33, 0.33, 0.35)), ("p_ochre", (0.68, 0.48, 0.22)))
FRAME = (0.27, 0.25, 0.25)


def plate(k, rng, c, w, h, rot, axis_out, ribs=True):
    """one sheet, ribs down its length, a few bolts; c = middle, axis_out = the way it faces"""
    key, rgb = PLATES[rng.choices(range(7), (5, 2, 3, 2, 1.2, 2, 1.4))[0]]
    kk = rng.choice((.86, 1.0, 1.1))
    key, rgb = "%s%d" % (key, int(kk * 10)), tone(rgb, kk)
    k.box(key, rgb, c, (w, .05, h), rot)
    m = Euler(rot).to_matrix()
    if ribs:
        n = max(2, int(w / .3))
        for i in range(n):
            p = Vector(c) + m @ Vector(((i + .5) / n * w - w / 2, 0, 0)) + axis_out * .045
            k.box(key + "r", tone(rgb, 1.16), p, (.09, .07, h - .02), rot)
    else:
        for q in (-1, 1):
            p = Vector(c) + m @ Vector((0, 0, q * (h / 2 - .1))) + axis_out * .04
            k.box(key + "e", tone(rgb, .7), p, (w - .1, .05, .06), rot)


def scrap_wall(b, k, s, rng):
    for face in "SW":
        a, e = span(s, face)
        yaw = 0 if face == "S" else -math.pi / 2
        o = Vector((0, -1, 0)) if face == "S" else Vector((-1, 0, 0))
        cuts = {a - .12, e + .1}                   # sheets end where a door or a window does, so no hole is ever covered
        for p, q, _, _ in openings(s, face):
            cuts |= {max(a, p), min(e, q)}
        cuts = sorted(cuts)
        for p, q in zip(cuts, cuts[1:]):
            n = max(1, round((q - p) / rng.uniform(1.1, 1.9)))
            for i in range(n):
                w = (q - p) / n
                t = p + (i + .5) * w
                for lo, hi in free_runs(s, face, t - w / 2 + .05, t + w / 2 - .05):
                    z = lo
                    while z < hi - .05:
                        h = min(rng.uniform(1.3, 2.6), hi - z)
                        if hi - z - h < .5:
                            h = hi - z
                        lap = .1 if n > 1 else 0
                        plate(k, rng, on(s, face, t, .1 + rng.uniform(0, .07), z + h / 2), w + lap, h + (.08 if hi - z > h else 0),
                              (0, rng.uniform(-.018, .018), yaw), o, rng.random() < .72)
                        z += h
        for t in (a - .05, e + .02):               # corner posts and a rail under the roof
            k.box("frame", FRAME, on(s, face, t, .16, s["h"] / 2), (.2, .2, s["h"]), (0, 0, yaw))
        k.box("frame", FRAME, on(s, face, (a + e) / 2, .2, s["h"] - .1), (e - a + .3, .12, .2), (0, 0, yaw))
        for x, z, w, h in s[face]:                 # window frames of angle iron, a flap held up over it
            for q in (-1, 1):
                k.box("frame", FRAME, on(s, face, x + q * (w / 2 + .1), .2, z), (.12, .16, h + .2), (0, 0, yaw))
            k.box("frame", FRAME, on(s, face, x, .22, z - h / 2 - .1), (w + .4, .2, .1), (0, 0, yaw))
            if h > .7:
                key, rgb = PLATES[rng.choice((1, 3, 4, 6))]
                r = (-.75, 0, 0) if face == "S" else (0, .75, 0)
                sz = (w + .3, .05, .75) if face == "S" else (.05, w + .3, .75)
                k.box(key + "f", rgb, on(s, face, x, .46, z + h / 2 + .32), sz, r)
        if s.get("feet") is not False:             # tyres, a leaning sheet and a drum along the foot
            bad = [(p - .5, q + .5) for p, q, bo, _ in openings(s, face) if bo < .3]
            for i in range(int((e - a) / 2.6)):
                t = rng.uniform(a + .5, e - .5)
                if any(p < t < q for p, q in bad):
                    continue
                kind = rng.random()
                if kind < .4:
                    for j in range(rng.choice((1, 2, 3))):
                        k.rod("tyre", (0.16, 0.15, 0.15), on(s, face, t, .62, .24 * j), on(s, face, t, .62, .24 * j + .22), .36, .36, 12)
                        k.rod("tyre_in", (0.09, 0.08, 0.08), on(s, face, t, .62, .24 * j + .2), on(s, face, t, .62, .24 * j + .225), .19, .19, 10)
                elif kind < .7:
                    key, rgb = PLATES[rng.choice((0, 1, 4))]
                    k.rod(key + "d", rgb, on(s, face, t, .6, 0), on(s, face, t, .6, .88), .3, .3, 14)
                    for zz in (.25, .62):
                        k.rod(key + "b", tone(rgb, .7), on(s, face, t, .6, zz), on(s, face, t, .6, zz + .05), .32, .32, 14)
                else:
                    sz = (1.1, .05, 1.5) if face == "S" else (.05, 1.1, 1.5)
                    r = (-.32, 0, 0) if face == "S" else (0, .32, 0)
                    k.box("p_cream8", tone(PLATES[3][1], .86), on(s, face, t, .5, .72), sz, r)


def scrap_roof(b, k, s, rng):
    x0, y0, x1, y1 = s["w"]
    L, D = x1 - x0, y1 - y0
    if "gable" in s:
        rz, ez, hx, hy = s["gable"]
        ym = (y0 + y1) / 2
        slopes = [(Vector((-hx, ym, rz + .1)), Vector((0, q * hy, ez - rz)), 2 * hx) for q in (-1, 1)]
        top = rz
    else:                                          # one slope, high at the back: rain and dust run off to the front
        rise = min(1.5, D * .17)
        slopes = [(Vector((x0 - .45, y1 + .35, s["h"] + .35 + rise)), Vector((0, -(D + 1.0), -rise)), L + .9)]
        top = s["h"] + rise
        n = 8
        for i in range(n):                         # the wedge between wall and roof, seen from the west
            y = y0 + (i + .5) * D / n
            hh = .3 + rise * (y - y0) / D
            plate(k, rng, (x0 - .1, y, s["h"] + hh / 2), D / n + .06, hh, (0, 0, -math.pi / 2), Vector((-1, 0, 0)))
        k.box("shadow", (0.13, 0.11, 0.11), ((x0 + x1) / 2, y0 + .05, s["h"] + .16), (L - .2, .1, .3))
    for p0, dn, W in slopes:
        down = dn.normalized()
        A = Vector((1, 0, 0))
        n0 = A.cross(down)
        n0 = n0 if n0.z > 0 else -n0
        sl = dn.length
        rows = max(1, round(sl / 2.6))
        for r in range(rows):
            t = 0.0
            while t < W - .05:
                w = min(rng.uniform(.95, 1.5), W - t)
                key, rgb = PLATES[rng.choices(range(7), (6, 1.6, 4, 1.6, .7, 2, .5))[0]]
                kk = rng.choice((.84, .96, 1.08))
                key, rgb = "%s%d" % (key, int(kk * 10)), tone(rgb, kk)
                a0, a1 = sl * r / rows - .06, sl * (r + 1) / rows + rng.uniform(.02, .16)
                lift = .04 + .05 * (rows - r) + rng.uniform(0, .03)
                f = lambda u, v, t=t, w=w, a0=a0, a1=a1, lift=lift: p0 + A * (t + w * 1.05 * u) + down * (a0 + (a1 - a0) * v) + n0 * (lift + .045 * (1 + math.cos(u * w / .19 * math.tau)))
                k.grid(key, rgb, f, max(8, int(w / .19 * 4)), 1)
                t += w
        for r in range(rows + 1):                  # battens, and what holds the sheets down in a storm
            if r and rng.random() < .8:
                a = p0 + down * (sl * (r - .45) / rows) + n0 * .24
                k.rod("frame", FRAME, a + A * .3, a + A * (W - .3), .05, n=6)
        for i in range(int(W * sl / 16)):
            q = p0 + A * rng.uniform(.8, W - .8) + down * rng.uniform(.8, sl - .7) + n0 * .2
            if rng.random() < .6:
                k.rod("tyre", (0.16, 0.15, 0.15), q, q + n0 * .2, .36, .36, 12)
                k.rod("tyre_in", (0.09, 0.08, 0.08), q + n0 * .19, q + n0 * .21, .19, .19, 10)
            else:
                k.blob("stone%d" % (i % 2), STONE, q, (.5, .42, .34), i, .15, 7)
    # a stove pipe with a hat, a bent aerial, a tank on a stand
    px, py = x1 - 1.4, y1 - 1.3
    for a, c in (((px, py, top - .4), (px, py, top + 1.3)),):
        k.rod("pipe", (0.36, 0.34, 0.34), a, c, .15, n=9)
        k.rod("pipe", (0.36, 0.34, 0.34), (px, py, top + 1.4), (px, py, top + 1.65), .32, .04, 9)
        for zz in (.2, .8):
            k.rod("pipe_r", (0.52, 0.30, 0.18), (px, py, top + zz), (px, py, top + zz + .08), .175, n=9)
    if s.get("small") and s["h"] < 6:
        return
    ax = x0 + 1.2
    k.rod("frame", FRAME, (ax, y1 - .8, s["h"]), (ax + .15, y1 - .8, top + 3.0), .045, n=6)
    for i in range(4):
        k.rod("wire", (0.62, 0.60, 0.56), (ax - .6 + .1 * i + .1, y1 - .8, top + 1.7 + i * .35), (ax + .7 - .1 * i + .1, y1 - .8, top + 1.74 + i * .35), .025, n=5)
    if D > 5 and "gable" not in s:
        tx, ty = x0 + L * .34, y1 - 1.6
        for q in (-1, 1):
            for w in (-1, 1):
                k.rod("frame", FRAME, (tx + q * .62, ty + w * .5, top - .7), (tx + q * .62, ty + w * .5, top + .62), .06, n=6)
        k.rod("p_teal10", PLATES[1][1], (tx - 1.0, ty, top + 1.15), (tx + 1.0, ty, top + 1.15), .58, n=16)
        for q in (-.6, .6):
            k.rod("p_teal7", tone(PLATES[1][1], .7), (tx + q - .04, ty, top + 1.15), (tx + q + .04, ty, top + 1.15), .61, n=16)
        k.rod("pipe_r", (0.52, 0.30, 0.18), (tx + .9, ty - .3, top + .7), (tx + .9, y0 + 1.2, s["h"] + .75), .05, n=6)


def scrap_front(b, k, s, rng):
    """an awning made of one big hull panel, a string of lamps, crates to sit on, a painted sheet for a sign"""
    y0 = s["w"][1]
    d = s["door"][s.get("main", 0)]
    big = d[1] > 3
    x, wide, out, z = d[0], max(3.6, d[1] + 1.6), 2.3, 2.8 if not big else 3.7
    if "porch" in s and s["porch"][2] > 1:
        x = (s["porch"][0] + s["porch"][1]) / 2
        wide = max(wide, s["porch"][1] - s["porch"][0] + .7)
        out, z = s["porch"][2] + .8, s["porch"][3] + .25
    x0, x1 = x - wide / 2, x + wide / 2
    for q in (x0 + .1, x1 - .1):
        k.rod("frame", FRAME, (q, y0 - out + .1, 0), (q + rng.uniform(-.06, .06), y0 - out + .1, z), .075, n=7)
        k.rod("tyre", (0.16, 0.15, 0.15), (q, y0 - out + .1, 0), (q, y0 - out + .1, .2), .36, n=12)
        k.rod("frame", FRAME, (q, y0 - out + .1, z - .05), (q, y0, z + .3), .05, n=6)
    k.rod("frame", FRAME, (x0 - .2, y0 - out + .1, z), (x1 + .2, y0 - out + .1, z), .06, n=6)
    t = x0 - .25
    while t < x1 + .2:
        w = min(rng.uniform(1.0, 1.6), x1 + .25 - t)
        key, rgb = PLATES[rng.choice((1, 3, 4, 6, 0, 2))]
        o = out + rng.uniform(.1, .45)
        k.grid(key + "a", rgb, lambda u, v, t=t, w=w, o=o: Vector((t + w * 1.04 * u, y0 - o * v, z + .42 - .36 * v + .04 * (1 + math.cos(u * w / .19 * math.tau)))), max(8, int(w / .19 * 6)), 2)
        t += w
    n = 6                                          # lamps on a sagging wire
    pts = [(x0 + (x1 - x0) * i / 12, y0 - out - .02, z - .12 - .28 * math.sin(i / 12 * math.pi)) for i in range(13)]
    for a, c in zip(pts, pts[1:]):
        k.rod("wire_d", (0.15, 0.14, 0.14), a, c, .02, n=4)
    for i in range(1, n):
        p = pts[i * 2]
        b.box((p[0], p[1] - .02, p[2] - .1), (.13, .13, .15), b.m("lampglow", LANTERN), glow=True)
    k.box("p_dark8", tone(PLATES[5][1], .86), (d[0], y0 - .06, .07), (d[1] + .6, 1.6, .1))
    if not big:
        k.box("crate", (0.46, 0.36, 0.25), (x1 - .5, y0 - .55, .3), (.62, .55, .6), (0, 0, .2))
        k.box("crate_l", (0.55, 0.44, 0.31), (x1 - .5, y0 - .55, .62), (.68, .6, .05), (0, 0, .2))
        key, rgb = PLATES[rng.choice((4, 6))]
        k.box(key + "s", rgb, (x0 - .55, y0 - .3, 1.75), (1.0, .06, .62), (0, .06, 0)) if x0 - 1.2 > s["w"][0] and not any(p < x0 and q > x0 - 1.1 and bo < 2.1 and tp > 1.4 for p, q, bo, tp in openings(s, "S")) else None


# ------------------------------------------------------------------ salt: sawn blocks from the flats, canvas against the glare
SALT = (0.93, 0.86, 0.80)
CRUST = (0.92, 0.88, 0.85)
CANVAS = (0.78, 0.68, 0.52)
BLEACH = (0.62, 0.55, 0.47)


def salt_wall(b, k, s, rng):
    """big sawn blocks in even courses, every one a little different: white, rose, grey; worn round at the foot"""
    for face in "SW":
        a, e = span(s, face)
        yaw = 0 if face == "S" else math.pi / 2
        n = max(1, round(s["h"] / .56))
        dz = s["h"] / n
        for j in range(n):
            z = j * dz
            t = a - .15 - (.55 if j % 2 else 0)
            while t < e + .12:
                w = 1.1 * rng.uniform(.92, 1.08)
                p, q = max(t, a - .15), min(t + w, e + .1)
                for c0, c1, bo, tp in openings(s, face):
                    if bo < z + dz * .6 and tp > z + dz * .4:
                        if c0 <= p and c1 >= q:
                            q = p
                        elif c0 < q and c1 >= q:
                            q = c0
                        elif c1 > p and c0 <= p:
                            p = c1
                        elif c0 > p and c1 < q:
                            q = c0
                if q - p > .1:
                    rgb = rng.choices((SALT, (0.91, 0.74, 0.68), (0.80, 0.76, 0.75), (0.97, 0.93, 0.88)), (5, 1.6, 1.4, 2))[0]
                    key, c = shades(rng, "salt%d" % int(rgb[1] * 100), rgb, (.88, .96, 1.0, 1.05))
                    o = .08 + .1 * (1 - z / s["h"]) + rng.uniform(0, .035)
                    k.box(key, c, on(s, face, (p + q) / 2, o - .1, z + dz / 2), (q - p - .045, .34, dz - .045), (0, 0, yaw), .012, rng)
                t += w
        for x, z, w, h in s[face]:                 # bleached timber round the windows, a canvas blind rolled over them
            if z - h / 2 > 2.6 and h < .9:
                continue
            k.box("bleach", BLEACH, on(s, face, x, .22, z + h / 2 + .13), (w + .7, .3, .2), (0, 0, yaw))
            k.box("bleach", BLEACH, on(s, face, x, .24, z - h / 2 - .12), (w + .5, .34, .12), (0, 0, yaw))
            g = [on(s, face, x + q * (w / 2 + .12), o, zz) for q, o, zz in ((-1, .3, z + h / 2 + .12), (1, .3, z + h / 2 + .12), (1, .85, z + h * .12), (-1, .85, z + h * .12))]
            cloth(k, "cl_canvas", CANVAS, *g, sag=.03, seed=x)
            for q in (-1, 1):
                k.rod("bleach", BLEACH, on(s, face, x + q * (w / 2 + .12), .1, z - h * .1), on(s, face, x + q * (w / 2 + .12), .85, z + h * .12), .03, n=5)
        if s.get("feet") is False:
            continue
        op = [(p - .3, q + .3) for p, q, bo, _ in openings(s, face) if bo < .3]
        for i in range(int((e - a) * 2.2)):        # crystals grown up the foot of the wall
            t = rng.uniform(a - .3, e + .3)
            if any(p < t < q for p, q in op):
                continue
            r = rng.uniform(.14, .42)
            k.box("crust%d" % (i % 3), tone(CRUST, (.9, .98, 1.04)[i % 3]), on(s, face, t, .2 + rng.uniform(0, .35), r * .3), (r, r, r), (rng.random() * 3, rng.random() * 3, rng.random() * 3))


def salt_roof(b, k, s, rng):
    """a low salt parapet and over it a canvas roof on masts: the sun never reaches the flat roof below"""
    x0, y0, x1, y1 = s["w"]
    ym = (y0 + y1) / 2
    H = s["h"] + .3 if "gable" not in s else s["gable"][0] + .1
    if "gable" not in s:
        for (ax, ay), (bx, by) in (((x0, y0), (x1, y0)), ((x0, y0), (x0, y1)), ((x0, y1), (x1, y1)), ((x1, y0), (x1, y1))):
            L = math.hypot(bx - ax, by - ay)
            n = int(L / .95)
            for i in range(n):
                f = (i + .5) / n
                gap = i % 3 == 1
                key, c = shades(rng, "salt78", SALT, (.9, .97, 1.03))
                k.box(key, c, (ax + (bx - ax) * f, ay + (by - ay) * f, H + (.0 if gap else .08)), (L / n - .04 if by == ay else .4, .4 if by == ay else L / n - .04, .4 if gap else .56), (0, 0, 0), .015, rng)
        k.grid("roof_s", tone(SALT, .86), lambda u, v: Vector((x0 + (x1 - x0) * u, y0 + (y1 - y0) * v, H + .1)), 2, 2, False)
    # masts along the middle, canvas falling from them to the edges in bays
    L = x1 - x0
    n = max(1, round(L / 4.4))
    up, edge = H + (2.6 if not s.get("small") else 2.1), H + 1.0
    if "gable" in s:
        up, edge = H + .9, s["gable"][1] + .35
    over = .75
    xs = [x0 - over + (L + 2 * over) * i / n for i in range(n + 1)]
    for i, x in enumerate(xs):
        hx = min(max(x, x0 + .2), x1 - .2)
        k.rod("bleach", BLEACH, (hx, ym, H - .1), (hx, ym, up + .5), .09, .06, 7)
        for q in (-1, 1):
            yy = ym + q * ((y1 - y0) / 2 + over)
            k.rod("bleach", BLEACH, (hx, ym + q * ((y1 - y0) / 2 - .1), H - .2), (x, yy, edge + .05), .055, n=6)
    for i in range(n):
        a, e = xs[i], xs[i + 1]
        key, c = [("cl_canvas", CANVAS), ("cl_canvas2", tone(CANVAS, 1.1)), ("cl_patch", (0.66, 0.47, 0.38))][(i * 2 + len(xs)) % 3 if n > 2 else i % 2]
        for q in (-1, 1):
            def f(u, v, a=a, e=e, q=q, i=i):
                z = up + (edge - up) * v ** .82
                bel = math.sin(u * math.pi)
                z -= bel * (.42 * (1 - v) * .7 + .30 * v)
                y = ym + q * ((y1 - y0) / 2 + over - .22 * bel * v) * v
                return Vector((a + (e - a) * u, y, z + .04 * noise.noise(Vector((u * 4, v * 4, i * 3 + q)))))
            k.grid(key, c, f, 14, 14)


def salt_front(b, k, s, rng):
    y0 = s["w"][1]
    d = s["door"][s.get("main", 0)]
    big = d[1] > 3
    x, wide, out, z = d[0], max(3.8, d[1] + 1.6), 2.6, 2.75 if not big else 3.7
    if "porch" in s and s["porch"][2] > 1:
        x = (s["porch"][0] + s["porch"][1]) / 2
        wide = max(wide, s["porch"][1] - s["porch"][0] + .7)
        out, z = s["porch"][2] + 1.0, s["porch"][3] + .3
    x0, x1 = x - wide / 2, x + wide / 2
    cloth(k, "cl_patch", (0.66, 0.42, 0.34), (x0, y0 + .02, z + .5), (x1, y0 + .02, z + .5), (x1 + .2, y0 - out, z - .1), (x0 - .2, y0 - out, z - .05), .22, 3)
    for q, xx in ((-1, x0 - .2), (1, x1 + .2)):
        k.rod("bleach", BLEACH, (xx, y0 - out, 0), (xx, y0 - out, z), .08, .06, 7)
        k.rod("rope", (0.55, 0.47, 0.36), (xx, y0 - out, z - .05), (xx + q * .5, y0 - out - 1.0, 0), .045, n=4)
        k.blob("salt78_0", SALT, (xx, y0 - out, .14), (.6, .6, .42), xx, .12, 7)
    lantern(b, k, x0 + .5, y0 - out + .25, z - .5)
    k.box("bleach", BLEACH, (d[0], y0 - .55, .07), (d[1] + .8, 1.0, .12))
    if big:
        return
    # cut blocks waiting to be sold, a rake
    bx = x1 - .35
    for i, (dx, dy, zz) in enumerate(((0, 0, .22), (.62, .05, .22), (.28, .03, .66))):
        k.box("salt8%d" % i, tone(SALT, (1.05, .96, 1.1)[i]), (bx + dx - .3, y0 - .6 + dy, zz), (.56, .5, .42), (0, 0, .1 * i), .015, rng)
    k.rod("bleach", BLEACH, (x0 + .35, y0 - .6, 0), (x0 + .25, y0 - .12, 2.0), .03, n=5)
    k.box("bleach", BLEACH, (x0 + .25, y0 - .12, 2.0), (.6, .06, .1))


def rw_scrap(b, k, s, rng):
    r, h, a = s["round"], s["h"], -math.pi
    while a < math.pi:
        w = rng.uniform(.8, 1.3)
        o = round_open(s, a + w / r / 2, w / 2 - .2)
        for lo, hi in ({"d": ((2.5, h),), "w": ((0, 1.05), (2.25, h)), "": ((0, h),)}[o]):
            plate(k, rng, ring(r, a + w / r / 2, (lo + hi) / 2, .1 + rng.uniform(0, .06)), w + .06, hi - lo, (0, 0, a + w / r / 2 + math.pi / 2), Vector(ring(1, a + w / r / 2, 0)))
        a += w / r
    round_windows(k, s, FRAME, "frame")
    for z in (.5, h - .3):
        for i in range(48):
            p, q = i / 48 * math.tau, (i + 1) / 48 * math.tau
            if z > 1 or not round_open(s, (p + q) / 2, .3) == "d":
                k.rod("frame", FRAME, ring(r, p, z, .22), ring(r, q, z, .22), .05, n=5)


def rr_scrap(b, k, s, rng):
    r, h = s["round"] + .5, s["h"]
    n = 22
    for i in range(n):
        key, rgb = PLATES[rng.choices(range(7), (6, 1.6, 4, 1.6, .7, 2, .5))[0]]
        kk = rng.choice((.84, .96, 1.08))
        lift = rng.uniform(0, .08)
        def f(u, v, i=i, lift=lift):
            a = (i + u * 1.06) / n * math.tau
            rr = .5 + (r - .5 + lift * 2) * v
            return Vector((math.cos(a) * rr, math.sin(a) * rr, h + 2.5 * (1 - v) + .05 + lift + .05 * abs(math.sin(u * math.pi * 3)) * v))
        k.grid("%s%d" % (key, int(kk * 10)), tone(rgb, kk), f, 12, 3)
    k.rod("pipe", (0.36, 0.34, 0.34), (0, 0, h + 2.3), (0, 0, h + 3.6), .4, .3, 12)
    k.rod("pipe_r", (0.52, 0.30, 0.18), (0, 0, h + 3.7), (0, 0, h + 4.0), .62, .05, 12)
    for i in range(5):
        a = rng.random() * math.tau
        q = Vector((math.cos(a) * r * .7, math.sin(a) * r * .7, h + .95))
        k.rod("tyre", (0.16, 0.15, 0.15), q, q + Vector((0, 0, .2)), .36, .36, 12)


def rw_salt(b, k, s, rng):
    round_courses(k, s, rng, "salt78", SALT, (.9, 1.15), (.5, .56), .12, .04, (.88, .95, 1.0, 1.05))
    round_windows(k, s, BLEACH, "bleach")


def rr_salt(b, k, s, rng):
    r, h = s["round"] + .9, s["h"]
    n = 9
    k.rod("bleach", BLEACH, (0, 0, h), (0, 0, h + 4.1), .11, .07, 8)
    for i in range(n):
        key, c = (("cl_canvas", CANVAS), ("cl_canvas2", tone(CANVAS, 1.1)), ("cl_patch", (0.66, 0.47, 0.38)))[i % 3]
        def f(u, v, i=i):
            a = (i + u) / n * math.tau
            bel = math.sin(u * math.pi)
            rr = .12 + (r - .3 * bel * v) * v
            return Vector((math.cos(a) * rr, math.sin(a) * rr, h + 3.6 - 3.2 * v ** .72 - .22 * bel * v))
        k.grid(key, c, f, 12, 16)
        a = i / n * math.tau
        k.rod("bleach", BLEACH, ring(s["round"], a, h - .1), ring(r, a, h + .42), .05, n=6)


# ------------------------------------------------------------------ canyon: cut sandstone in bands, flat roofs lived on
REDS = ((0.66, 0.36, 0.24), (0.76, 0.50, 0.34), (0.86, 0.68, 0.50), (0.55, 0.28, 0.21), (0.72, 0.42, 0.29))      # the layers of the cliff it was cut from
REDSAND = (0.74, 0.40, 0.25)
TURQ = (0.20, 0.50, 0.50)
CHILI = (0.62, 0.13, 0.10)


def cliff_stone(rng, z):
    """the wall goes up in the order the cliff lies in: wide bands of one colour, a pale one between"""
    i = (0, 0, 3, 1, 2, 4, 4, 0, 2, 1, 3, 4, 0, 1, 2, 4)[int(z / .52) % 16]
    return shades(rng, "red%d_" % i, REDS[i], (.86, .95, 1.03, 1.1))


def canyon_wall(b, k, s, rng):
    stone_wall(b, k, s, rng, cliff_stone, (.40, .56), (.75, 1.9), tone(REDS[2], 1.08), TURQ, ("sand", REDSAND))
    for face in "SW":
        a, e = span(s, face)
        yaw = 0 if face == "S" else math.pi / 2
        z = s["h"] - .22                                     # a carved course under the roof: little steps, cut in rows
        k.box("red2_l", tone(REDS[2], 1.05), on(s, face, (a + e) / 2, .16, z + .16), (e - a + .5, .42, .14), (0, 0, yaw))
        t = a + .2
        while t < e - .1:
            k.box("red3_1", REDS[3], on(s, face, t, .2, z - .02), (.26, .3, .24), (0, 0, yaw))
            k.box("red2_l", tone(REDS[2], 1.05), on(s, face, t + .28, .16, z + .02), (.2, .26, .16), (0, 0, yaw))
            t += .56
        t = a + 1.0                                          # beam ends
        while t < e - .6:
            zz = z - .5
            if not any(p - .1 < t < q + .1 and bo < zz + .1 and tp > zz - .12 for p, q, bo, tp in openings(s, face)):
                k.rod("pole", tone(POLE, 1.1), on(s, face, t, -.05, zz), on(s, face, t, .52, zz), .1, n=7)
            t += 1.6
    # chillies hung up to dry from the beams beside the door
    if s["door"]:
        d = s["door"][s.get("main", 0)]
        for q in (-1, 1):
            t = d[0] + q * (d[1] / 2 + .75)
            if any(p < t + .2 and w > t - .2 and bo < 2.4 for p, w, bo, _ in openings(s, "S")):
                continue
            for i in range(9):
                k.blob("chili%d" % (i % 3), tone(CHILI, (.8, 1.0, 1.25)[i % 3]), (t + rng.uniform(-.07, .07), s["w"][1] - .5, 2.35 - i * .11), (.24, .2, .2), i, .3, 6)
            k.rod("rope", (0.70, 0.60, 0.42), (t, s["w"][1] - .48, 2.7), (t, s["w"][1] - .48, 2.3), .025, n=5)


def cap_run(k, rng, p, q, z, high, corner=.45):
    """a parapet of cut blocks from p to q with a pale cap on it, stepped up at both ends"""
    p, q = Vector((*p, 0)), Vector((*q, 0))
    L = (q - p).length
    d = (q - p).normalized()
    yaw = math.atan2(d.y, d.x)
    n = max(3, round(L / .95))
    w = L / n
    for i in range(n):
        h = high + (corner if i in (0, n - 1) else corner * .5 if i in (1, n - 2) and n > 5 else 0)
        c = p + d * ((i + .5) * w)
        zz = 0.0
        while zz < h - .05:
            hh = min(.36, h - zz)
            key, rgb = cliff_stone(rng, z + zz)
            k.box(key, rgb, (c.x, c.y, z + zz + hh / 2), (w - .03, .46, hh - .03), (0, 0, yaw), .015, rng)
            zz += hh
        k.box("red2_l", tone(REDS[2], 1.05), (c.x, c.y, z + h + .05), (w + .06, .6, .13), (0, 0, yaw), .015, rng)


def ladder(k, rng, foot, head, w=.5):
    a, c = Vector(foot), Vector(head)
    side = (c - a).cross(Vector((0, 0, 1))).normalized() * w / 2
    for q in (-1, 1):
        k.rod("pole", tone(POLE, 1.25), a + side * q, c + (c - a).normalized() * .5 + side * q * .8, .06, .05, 6)
    n = int((c - a).length / .36)
    for i in range(1, n + 1):
        m = a + (c - a) * (i / n)
        k.rod("pole", tone(POLE, 1.25), m - side * 1.15, m + side * 1.15, .04, n=5)


def canyon_roof(b, k, s, rng):
    x0, y0, x1, y1 = s["w"]
    if "gable" in s:                                         # stone flags on the old pitch, a rolled ridge
        rz, ez, hx, hy = s["gable"]
        ym = (y0 + y1) / 2
        for q in (-1, 1):
            down = Vector((0, q * hy, ez - rz)).normalized()
            n0 = Vector((0, q * (rz - ez), hy)).normalized()
            shingles(k, rng, Vector((x0 - .5, ym, rz + .1)), Vector((1, 0, 0)), down, x1 - x0 + 1.0, math.hypot(hy, rz - ez) + .15, n0, .12, "flag", (0.56, 0.34, 0.27), .75, (.6, 1.2), .1)
        zz = ez - .5                                         # the gable end laid in the same bands
        while zz < rz - .3:
            half = (1 - max(0, zz + .2 - ez) / (rz - ez)) * (y1 - y0) / 2 + .1
            t = ym - half
            while t < ym + half - .1:
                w = min(rng.uniform(.7, 1.4), ym + half - t)
                key, c = cliff_stone(rng, zz)
                k.box(key, c, (x0 - .08, t + w / 2, zz + .22), (.26, w - .03, .42), (0, 0, 0), .015, rng)
                t += w
            zz += .45
        for i in range(int((x1 - x0 + 1.0) / .7)):
            k.box("red2_l", tone(REDS[2], 1.05), (x0 - .15 + i * .7, ym, rz + .3), (.66, .5, .2), (rng.uniform(-.04, .04), 0, 0), .02, rng)
        return
    H = s["h"] + .3
    def fl(u, v):
        x, y = x0 + (x1 - x0) * u, y0 + (y1 - y0) * v
        c = min(x - x0, x1 - x, y - y0, y1 - y)
        return Vector((x, y, H + .12 + .22 * math.exp(-c * 2.0) + .05 * noise.noise(Vector((x * .5, y * .5, 2)))))
    k.grid("roof_r", tone(REDS[1], 1.0), fl, 40, 30)
    hi = .5 if not s.get("small") else .36
    for p, q in (((x0, y1), (x1, y1)), ((x1, y0), (x1, y1)), ((x0, y0), (x1, y0)), ((x0, y0), (x0, y1))):
        cap_run(k, rng, p, q, H - .28, hi + .28)
    for x in (x0 + 2.2, x1 - 2.4):                           # stone spouts
        k.box("red2_l", tone(REDS[2], 1.05), (x, y0 - .6, H + .1), (.3, 1.0, .2), (-.12, 0, 0))
    W, D = x1 - x0, y1 - y0
    if s.get("small") or min(W, D) < 3.4:
        return
    # the roof is a room: a hatch with its ladder, peppers and squash drying on mats, a water jar, a shade
    left = rng.random() < .5 and not s.get("terrace")
    m = -1 if left else 1
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    hx = cx - m * W * .28
    k.box("red2_l", tone(REDS[2], .98), (hx, y1 - 1.7, H + .2), (1.5, 1.5, .34), (0, 0, 0), .02, rng)
    k.box("shadow", (0.15, 0.10, 0.09), (hx, y1 - 1.7, H + .385), (1.0, 1.0, .02))
    ladder(k, rng, (hx - .1, y1 - 1.9, H - .2), (hx + .75, y1 - 1.35, H + 2.0))
    for i, (key, rgb, tint) in enumerate((("mat_o", OAT, CHILI), ("mat_y", (0.72, 0.60, 0.38), (0.86, 0.55, 0.16)))):
        ax, ay = cx - m * W * .24 + i * 1.9 * m, y0 + 1.35
        if D < 5 and i:
            break
        k.box(key, rgb, (ax, ay, H + .22), (1.55, 1.15, .04), (0, 0, rng.uniform(-.12, .12)))
        for _ in range(34):
            q = rng.choice((.8, 1.0, 1.2))
            k.blob("dry%d%d" % (i, int(q * 10)), tone(tint, q), (ax + rng.uniform(-.62, .62), ay + rng.uniform(-.42, .42), H + .28), (.2, .12, .1), rng.random() * 9, .2, 6)
    for dx, r, rgb in ((0, .42, REDS[0]), (.85, .3, TEAL), (.45, .22, OAT)):
        n = len(k.d)
        jx, jy = cx + m * (W * .5 - .95) - m * dx, y0 + .95 + (.55 if dx == .45 else 0)
        k.blob("rj%d" % int(r * 100), rgb, (jx, jy, H + .15 + r), (r * 2, r * 2, r * 2.2), 1, .02, 10)
        k.rod("rj%d" % int(r * 100), rgb, (jx, jy, H + .1 + r * 1.9), (jx, jy, H + .1 + r * 2.35), r * .5, r * .62, 10)
    sx0, sx1 = sorted((cx + m * W * .06, cx + m * (W * .5 - .8)))
    sy0, sy1 = max(y0 + 2.4, y1 - 4.2), y1 - .7
    if sx1 - sx0 > 1.8 and sy1 - sy0 > 1.4:
        ck, cc = rng.choice((("cl_t", tone(TURQ, .95)), ("cl_i", INDIGO), ("cl_y", OCHRE_C)))
        for x, y in ((sx0, sy0), (sx1, sy0), (sx0, sy1), (sx1, sy1)):
            k.rod("pole", POLE, (x, y, H), (x, y, H + 2.2), .075, .06, 7)
        # woven in stripes: three breadths sewn together, the middle one plain wool
        n = 5
        for i in range(n):
            u0, u1 = sx0 - .2 + (sx1 - sx0 + .4) * i / n, sx0 - .2 + (sx1 - sx0 + .4) * (i + 1) / n
            key, rgb = (ck, cc) if i % 2 == 0 else ("cl_o", OAT)
            sag = lambda t: -.34 * math.sin(math.pi * t)
            k.grid(key, rgb, lambda u, v, u0=u0, u1=u1: Vector((u0 + (u1 - u0) * u, sy0 - .2 + (sy1 - sy0 + .4) * v, H + 2.2 + .12 * v + sag(((u0 + (u1 - u0) * u) - sx0 + .2) / (sx1 - sx0 + .4)) * math.sin(math.pi * v))), 5, 14)
    # a chimney of pots without bottoms, one on the other
    px, py = hx - m * 1.0 if abs(hx - m * 1.6 - cx) < W / 2 - .6 else hx + m * 1.9, y1 - .55
    for i in range(3):
        lathe(k, "pot%d" % (i % 2), tone(REDS[0], (.9, 1.12)[i % 2]), px, py, [(.3, H + .1 + i * .6), (.36, H + .35 + i * .6), (.24, H + .72 + i * .6)], 12, i, .03)
    k.rod("soot", (0.16, 0.12, 0.11), (px, py, H + 1.9), (px, py, H + 1.94), .2, n=10)


def canyon_front(b, k, s, rng):
    """a portal of cut stone: two piers, a long lintel, poles from it back into the wall with brush laid over them"""
    y0 = s["w"][1]
    if "round" in s:
        y0 += .1
    d = s["door"][s.get("main", 0)]
    big = d[1] > 3
    wide, x = max(3.2, d[1] + 1.7), d[0]
    out, z = 2.3, 2.7 if not big else 3.7
    if "porch" in s and s["porch"][2] > 1:
        x = (s["porch"][0] + s["porch"][1]) / 2
        wide = max(wide, s["porch"][1] - s["porch"][0] + .9)
        out = s["porch"][2] + .95
        z = s["porch"][3] + .2
    x0, x1 = x - wide / 2, x + wide / 2
    for q in (x0, x1):
        zz = 0.0
        while zz < z - .05:
            hh = min(rng.uniform(.4, .52), z - zz)
            key, c = cliff_stone(rng, zz)
            w = .72 - .16 * zz / z
            k.box(key, c, (q, y0 - out, zz + hh / 2), (w, w, hh - .03), (0, 0, rng.uniform(-.02, .02)), .02, rng)
            zz += hh
    k.box("red2_l", tone(REDS[2], 1.05), (x, y0 - out, z + .17), (wide + 1.0, .7, .36), (0, 0, 0), .02, rng)
    n = max(3, int(wide / .8))                               # a stepped figure cut into the lintel
    for i in range(n):
        u = x0 + (i + .5) * wide / n
        k.box("red3_1", REDS[3], (u, y0 - out - .355, z + .12), (.36, .03, .1))
        k.box("red3_1", REDS[3], (u, y0 - out - .355, z + .22), (.18, .03, .1))
    n = int(wide / .55)
    for i in range(n + 1):
        u = x0 + .05 + (wide - .1) * i / n
        k.rod("pole", tone(POLE, 1.1), (u, y0 - out - .3, z + .42), (u, y0 + .05, z + .55), .075, .065, 6)
    reeds(k, rng, x0 - .2, x1 + .2, y0 + .02, y0 - out - .12, z + .68, z + .54)
    lantern(b, k, x0 + .55, y0 - out - .2, z - .42, (1.0, 0.66, 0.30))
    if big:
        return
    lantern(b, k, x1 - .55, y0 - out - .2, z - .42, (1.0, 0.66, 0.30))
    # a worn slab to step on, a bench block, a pot with something green
    k.box("red4_0", tone(REDS[4], 1.05), (d[0], y0 - out * .5, .06), (d[1] + 1.2, out * .95, .12), (0, 0, .01), .03, rng)
    if not any(p < x1 + 1.7 and q > x1 + .3 and bo < .9 for p, q, bo, _ in openings(s, "S")) and x1 + 1.8 < s["w"][2]:
        k.box("red1_0", REDS[1], (x1 + 1.05, y0 - .65, .24), (1.4, .6, .46), (0, 0, 0), .03, rng)
    jx = x0 - .75
    k.rod("rj_p", TURQ, (jx, y0 - out + .3, 0), (jx, y0 - out + .3, .5), .24, .32, 10)
    for i in range(7):
        a = i / 7 * math.tau
        k.rod("agave", (0.34, 0.47, 0.36), (jx, y0 - out + .3, .48), (jx + math.cos(a) * .42, y0 - out + .3 + math.sin(a) * .42, .98), .07, .012, 4)


def rw_canyon(b, k, s, rng):
    r, h, z = s["round"], s["h"], 0.0
    while z < h:
        dz = min(rng.uniform(.4, .54), h - z + .01)
        a = -math.pi + rng.uniform(0, .1)
        while a < math.pi:
            for w in (rng.uniform(.7, 1.3), .45, .25):       # smaller ones where a window is near
                o = round_open(s, a + w / r / 2, w / 2 - .1)
                if not o:
                    break
            if not (o == "d" and z < 2.4) and not (o == "w" and 1.0 < z + dz / 2 < 2.25):
                key, c = cliff_stone(rng, z)
                k.box(key, c, ring(r, a + w / r / 2, z + dz / 2, .2 - .14 * z / h), (.36, w - .04, dz - .04), (0, 0, a + w / r / 2), .02, rng)
            a += w / r
        z += dz
    round_windows(k, s, TURQ, "shut_o")
    r0 = s["round"]
    def f(u, v):
        a = u * math.tau
        hh = max(0, .28 + .4 * noise.noise(Vector((math.cos(a) * 1.4, math.sin(a) * 1.4, 3)))) if round_open(s, a, .3) != "d" else 0
        return Vector(ring(r0, a, hh * (1 - v) ** 1.6 + .015, .15 + v * (.4 + hh * 2)))
    k.grid("sand", REDSAND, f, 72, 6)


def rr_canyon(b, k, s, rng):
    """a round council house: a flat earth roof inside a ring of blocks, a hatch in the middle with the ladder out of it"""
    r, h = s["round"], s["h"]
    k.grid("roof_r", REDS[1], lambda u, v: Vector((math.cos(u * math.tau) * r * v, math.sin(u * math.tau) * r * v, h + .5 - .3 * v * v)), 48, 8)
    n = 26
    for i in range(n):
        a = (i + .5) / n * math.tau
        up = .55 + (.28 if i % 4 == 0 else 0)
        for j in range(2):
            key, c = cliff_stone(rng, h + j * .52)
            k.box(key, c, ring(r, a, h + up * (j + .5) / 2, .02), (.46, math.tau * r / n - .03, up / 2 - .02), (0, 0, a), .015, rng)
        k.box("red2_l", tone(REDS[2], 1.05), ring(r, a, h + up + .05, .02), (.6, math.tau * r / n + .05, .12), (0, 0, a))
    for i in range(12):
        a = i / 12 * math.tau
        if round_open(s, a, .3) != "d":
            k.rod("pole", tone(POLE, 1.1), ring(r, a, h - .3), ring(r, a, h - .3, .55), .1, n=7)
    k.box("red2_l", tone(REDS[2], 1.0), (0, 0, h + .62), (1.9, 1.9, .3), (0, 0, .2), .02, rng)
    k.box("shadow", (0.15, 0.10, 0.09), (0, 0, h + .78), (1.2, 1.2, .02), (0, 0, .2))
    ladder(k, rng, (-.2, -.2, h + .2), (.75, .5, h + 2.7))
    for i in range(3):
        lathe(k, "pot%d" % (i % 2), tone(REDS[0], (.9, 1.12)[i % 2]), -2.3, 1.2, [(.3, h + .35 + i * .6), (.36, h + .6 + i * .6), (.24, h + .97 + i * .6)], 12, i, .03)


# ------------------------------------------------------------------ fell: thick grey walls with lichen, roped-down thatch (bare windy uplands)
FELL = ((0.47, 0.465, 0.47), (0.40, 0.40, 0.42), (0.56, 0.54, 0.51), (0.44, 0.40, 0.37))
LICHEN = ((0.60, 0.55, 0.33), (0.64, 0.64, 0.57), (0.60, 0.45, 0.27))
LIME = (0.84, 0.81, 0.73)
SEA = (0.17, 0.33, 0.47)
THATCH = (0.62, 0.52, 0.34)
TURF = (0.38, 0.38, 0.22)
PEAT = (0.31, 0.215, 0.16)
NET = (0.76, 0.68, 0.50)


def fell_stone(rng, z):
    if rng.random() < .08:
        i = rng.choice((0, 0, 1, 1, 1, 2))
        return "lich%d" % i, LICHEN[i]
    i = rng.choice((0, 0, 0, 1, 1, 2, 3))
    return shades(rng, "fell%d_" % i, FELL[i], (.8, .93, 1.05, 1.16))


def fell_wall(b, k, s, rng):
    stone_wall(b, k, s, rng, fell_stone, (.24, .46), (.4, 1.35), LIME, SEA, ("turf", TURF))


def thatch(k, rng, at, m, n, across, along, dense=9.0, stones=True):
    """a skin of straw on the surface at(s, t) (both -1..1, t runs from eave to eave over the ridge), then the ropes that
    hold it down in the wind and the stones on their ends. m, n = its size in metres along s and over t"""
    ease = lambda q: math.sin(q * math.pi / 2)
    k.grid("thatch_b", tone(THATCH, .74), lambda u, v: at(ease(2 * u - 1), ease(2 * v - 1)), max(16, int(m * 4)), 40)
    for _ in range(int(m * n * dense)):
        s, t = rng.uniform(-.995, .995), ease(rng.uniform(-.93, .93))
        e = 1 if t > 0 else -1
        p, q, r = at(s, t), at(s, max(-1, min(1, t + .05 * e))), at(min(1, s + .01), t)
        d, a = q - p, r - p
        if d.length < 1e-4 or a.length < 1e-5:
            continue
        d.normalize()
        a = (a - d * a.dot(d)).normalized()
        nn = a.cross(d)
        nn = nn if nn.z > 0 else -nn
        old = noise.noise(Vector((p.x * .35, p.y * .5, 4))) > .22
        key, c = shades(rng, "thatch_o" if old else "thatch", (0.47, 0.43, 0.32) if old else THATCH, (.86, .94, 1.02, 1.09))
        k.box(key, c, p + nn * .045, (rng.uniform(.05, .13), rng.uniform(.4, 1.0) * (1 - .45 * abs(t)), .05), frame(a, d, nn))
    for s in across:
        pts = [at(s, ease(i / 14 - 1)) + Vector((0, 0, .07)) for i in range(29)]
        tube(k, "net", NET, pts, lambda i: .085, 6)      # (thick enough to stay a line in the game's pixels)
        for p in ((pts[0], pts[-1]) if stones else ()):
            z = p.z - rng.uniform(.85, 1.3)
            k.rod("net", NET, p, (p.x, p.y, z), .04, n=5)
            key, c = shades(rng, "fell2_", FELL[2], (.86, 1.0, 1.14))
            k.blob(key, c, (p.x, p.y, z - .12), (.42, .34, .4), rng.random() * 9, .12, 8)
    for t in along:
        tube(k, "net", NET, [at(ease(i / 18 - 1) * .985, t) + Vector((0, 0, .08)) for i in range(37)], lambda i: .08, 6)


def cushion(x0, y0, x1, y1, z0, rise, end, turn=False):
    """a thatched roof's shape: steep at the eaves, round over the top. end = how blunt its two ends are"""
    def at(s, t):
        z = z0 + rise * max(0, 1 - abs(t) ** 2.3) ** .72 * max(0, 1 - abs(s) ** end) ** .6
        a, c = (t, s) if turn else (s, t)
        return Vector(((x0 + x1) / 2 + (x1 - x0) / 2 * a, (y0 + y1) / 2 + (y1 - y0) / 2 * c, z))
    return at


def fell_roof(b, k, s, rng):
    x0, y0, x1, y1 = s["w"]
    o = .55
    turn = y1 - y0 > x1 - x0
    m, w = (y1 - y0, x1 - x0) if turn else (x1 - x0, y1 - y0)
    if "gable" in s:
        rz, ez, hx, hy = s["gable"]
        z0, rise, end, o = ez - .1, rz - ez + 1.25, 46, hx - x1 + .35
    else:
        z0, rise, end = s["h"] + .12, w * .29 + .75, max(3.0, m / w * 3.6)
    at = cushion(x0 - o, y0 - o, x1 + o, y1 + o, z0, rise, end, turn)
    n = max(3, round((m + 1) / 1.9))
    thatch(k, rng, at, m + 2 * o, w * 1.25 + 2 * o, [((i + .5) / n * 2 - 1) * .97 for i in range(n)], (-.62, 0, .62) if w > 5 else (0,))
    X0, X1, Y0, Y1 = x0 - o + .1, x1 + o - .1, y0 - o + .1, y1 + o - .1
    edge = [(X0, Y0), (X1, Y0), (X1, Y1), (X0, Y1), (X0, Y0)]
    tube(k, "thatch_b", tone(THATCH, .74), [(p[0] + (q[0] - p[0]) * i / 12, p[1] + (q[1] - p[1]) * i / 12, z0 - .02 + rng.uniform(-.02, .02)) for p, q in zip(edge, edge[1:]) for i in range(13)], lambda i: .2, 8)
    # turf laid along the ridge, and what has seeded itself in it
    for i in range(int(m * 2.2)):
        q = at(rng.uniform(-.84, .84), rng.gauss(0, .07))
        key, c = shades(rng, "turf", TURF, (.8, 1.0, 1.2))
        k.blob(key, c, q + Vector((0, 0, .02)), (.62, .5, .22), i, .15, 7)
    if m > 6 and not s.get("terrace") and s.get("front") is not False:
        q = at(rng.choice((-.62, .62)), .1)
        stone_stack(k, rng, q.x, q.y, q.z - .7, q.z + .95, .85)


def lime_door(k, s, x, w, h, out):
    """a limewashed frame round an opening, so it is found in fog"""
    y = s["w"][1] - out
    for q in (-1, 1):
        k.box("lime", LIME, (x + q * (w / 2 + .2), y, h / 2), (.34, .3, h), (0, 0, 0))
    k.box("lime", LIME, (x, y, h + .16), (w + .9, .34, .36))


def fell_front(b, k, s, rng):
    """a storm porch: two thick walls and a small roped roof, so one door is shut before the other is opened"""
    y0 = s["w"][1]
    d = s["door"][s.get("main", 0)]
    big = d[1] > 3
    for e in s["door"]:
        if e[1] > 3:
            lime_door(k, s, e[0], e[1], e[2], .22)
    if big:
        return
    wide, x, out, z = d[1] + 1.5, d[0], 1.75, 2.55
    if "porch" in s and s["porch"][2] > 1:
        x, wide = (s["porch"][0] + s["porch"][1]) / 2, max(wide, s["porch"][1] - s["porch"][0] + .7)
        out, z = s["porch"][2] + .4, s["porch"][3] + .15
    for q in (-1, 1):
        zz = 0.0
        while zz < z - .04:
            hh, t = min(rng.uniform(.26, .42), z - zz), 0.0
            while t < out - .02:
                w = min(rng.uniform(.4, .9), out - t)
                w = out - t if out - t - w < .25 else w
                key, c = fell_stone(rng, zz)
                k.box(key, c, (x + q * wide / 2, y0 - t - w / 2, zz + hh / 2), (.58, w - .03, hh - .03), (0, 0, 0), .025, rng)
                t += w
            zz += hh
        k.box("lime", LIME, (x + q * wide / 2, y0 - out - .03, z / 2), (.5, .14, z), (0, 0, 0), .012, rng)
    k.box("post_f", (0.36, 0.27, 0.20), (x, y0 - out + .1, z + .05), (wide + .7, .36, .3), (0, 0, 0), .01, rng)
    at = cushion(x - wide / 2 - .6, y0 - out - .35, x + wide / 2 + .6, y0 + .3, z + .12, 1.05, 4.0, True)
    thatch(k, rng, at, out + .7, wide + 1.4, (-.45, .3), (), 12)
    X0, X1, Y0 = x - wide / 2 - .52, x + wide / 2 + .52, y0 - out - .28
    tube(k, "thatch_b", tone(THATCH, .74), [(X0, y0, z + .12), (X0, Y0, z + .12), (X0 + .01, Y0, z + .12), (X1 - .01, Y0, z + .12), (X1, Y0, z + .12), (X1, y0, z + .12)], lambda i: .15, 8)
    lantern(b, k, x + wide / 2 - .1, y0 - out - .28, z - .5, (1.0, 0.70, 0.36))
    k.box("fell2_1", FELL[2], (x, y0 - out - .35, .05), (wide * .7, .8, .12), (0, 0, .02), .03, rng)
    # the winter's peat, stacked to dry in the lee of the porch
    r0 = x + wide / 2 + .5
    if "round" not in s and r0 + 1.7 < s["w"][2] and not any(p < r0 + 1.7 and q > r0 and bo < .5 for p, q, bo, _ in openings(s, "S")):
        for j in range(5):
            for i in range(5 - j // 2):
                key, c = shades(rng, "peat", PEAT, (.8, 1.0, 1.25))
                k.box(key, c, (r0 + .2 + i * .33 + j * .06, y0 - .55, .1 + j * .19), (.29, .62, .16), (0, 0, rng.uniform(-.1, .1)), .02, rng)


def rw_fell(b, k, s, rng):
    r, h, z = s["round"], s["h"], 0.0
    while z < h:
        dz = min(rng.uniform(.26, .42), h - z + .01)
        a = -math.pi + rng.uniform(0, .1)
        while a < math.pi:
            for w in (rng.uniform(.5, 1.05), .4, .22):
                o = round_open(s, a + w / r / 2, w / 2 - .1)
                if not o:
                    break
            if not (o == "d" and z < 2.4) and not (o == "w" and 1.0 < z + dz / 2 < 2.25):
                key, c = fell_stone(rng, z)
                k.box(key, c, ring(r, a + w / r / 2, z + dz / 2, .2 - .14 * z / h), (.36, w - .04, dz - .04), (0, 0, a + w / r / 2), .025, rng)
            a += w / r
        z += dz
    round_windows(k, s, LIME, "lintel")
    def f(u, v):
        a = u * math.tau
        hh = max(0, .3 + .4 * noise.noise(Vector((math.cos(a) * 1.4, math.sin(a) * 1.4, 3)))) if round_open(s, a, .3) != "d" else 0
        return Vector(ring(r, a, hh * (1 - v) ** 1.6 + .015, .15 + v * (.4 + hh * 2)))
    k.grid("turf", TURF, f, 72, 6)


def rr_fell(b, k, s, rng):
    r, h = s["round"] + .6, s["h"]
    def at(q, t):                                            # round by round: q is the way about, t from eave to eave over the top
        a = (q + 1) * math.pi / 2
        return Vector((math.cos(a) * r * t, math.sin(a) * r * t, h + .1 + 3.1 * max(0, 1 - abs(t) ** 2.0) ** .78))
    thatch(k, rng, at, 2 * r, 2.2 * r, [i / 3 - 5 / 6 for i in range(6)], (), 8)
    for t in (.35, .72):
        tube(k, "net", NET, [at(-1, 0) * 0 + Vector((math.cos(i / 40 * math.tau) * r * t, math.sin(i / 40 * math.tau) * r * t, at(0, t).z + .08)) for i in range(41)], lambda i: .08, 6)
    tube(k, "thatch_b", tone(THATCH, .74), [ring(r - .1, i / 48 * math.tau, h + .08) for i in range(49)], lambda i: .2, 8)
    for i in range(16):
        a, q = rng.uniform(0, math.tau), rng.uniform(0, .16)
        p = at(0, q)
        k.blob(*shades(rng, "turf", TURF, (.8, 1.0, 1.2)), (math.cos(a) * r * q, math.sin(a) * r * q, p.z + .03), (.6, .5, .22), i, .15, 7)
    stone_stack(k, rng, 1.2, 1.2, h + 2.0, h + 4.0, .85)


STYLES = {
    "fell": {"wall": fell_wall, "roof": fell_roof, "front": fell_front},
    "canyon": {"wall": canyon_wall, "roof": canyon_roof, "front": canyon_front},
    "scrap": {"wall": scrap_wall, "roof": scrap_roof, "front": scrap_front},
    "salt": {"wall": salt_wall, "roof": salt_roof, "front": salt_front},
    "log": {"wall": log_wall, "roof": log_roof, "front": forest_front},
    "stone": {"wall": stone_wall, "roof": stone_roof, "front": stone_front},
    "dune": {"wall": dune_wall, "roof": dune_roof, "front": desert_front},
    "forest": {"wall": forest_wall, "roof": forest_roof, "front": forest_front},
    "desert": {"wall": desert_wall, "roof": desert_roof, "front": desert_front},
}
ROUND_STYLES = {q: {"wall": globals()["rw_" + q], "roof": globals()["rr_" + q], "front": round_front(STYLES[q]["front"])} for q in STYLES}
GRADS = {"clay": {"grad": (tone(CLAY, 1.1), 3.4)}, "sand": {"grad": (tone(SANDC, 1.06), .7)}}
SLOTS = ("wall", "roof", "front")
WEARS = {"fell": dict(rust=-1.5, dust=.18, streak=.6, fade=.2, seed=7, splash=.5, fade_rgb=(0.70, 0.70, 0.64), streak_rgb=(0.24, 0.24, 0.24), dust_rgb=(0.50, 0.42, 0.34)),
         "scrap": dict(rust=.55, dust=.4, streak=.8, fade=.35, seed=5, splash=.5),
         "canyon": dict(rust=-1.5, dust=.35, streak=.5, fade=.25, seed=4, splash=.6, fade_rgb=(0.86, 0.66, 0.48), streak_rgb=(0.36, 0.19, 0.15), dust_rgb=(0.80, 0.46, 0.30)),
         "salt": dict(rust=-1.5, dust=.3, streak=.45, fade=.5, seed=9, splash=.6, fade_rgb=(0.93, 0.86, 0.78), streak_rgb=(0.42, 0.33, 0.28), dust_rgb=(0.86, 0.72, 0.60))}


def make(base, style, slots, sc, tmp, whole=False, top=True):
    """one cell: these slots of this style over this base. whole = the base in the picture too (for looking at)"""
    fn, _, fw, fd = T.KINDS[base]
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob, do_unlink=True)
    C.MATS.clear()
    for m in list(bpy.data.materials):
        bpy.data.materials.remove(m)
    C.HGT[0] = T.RANGE
    C.WEAR[0] = WEARS.get(style)
    b = T.B()
    h, _ = fn(b)
    under = list(b.root.children_recursive)
    glow0 = list(b.glow)
    if not whole:
        b.glow = []
    s = SHAPE[base]
    for slot in slots:
        for i, w in enumerate(s.get("wings", [s])):
            if slot == "front" and w.get("front") is False:
                continue
            rng = random.Random("%s %s %s %d" % (base, style, slot, i))
            k = Batch(b)
            k.z0 = w.get("z0", 0.0)
            n = len(b.glow)
            fns = ROUND_STYLES if "round" in s else STYLES
            fns[style][slot](b, k, w, rng)
            for ob in b.glow[n:]:
                ob.location.z += k.z0
            k.done({q: v for q, v in GRADS.items() if not (style == "dune" and q == "clay")})
    if not whole:
        for ob in under:
            ob.is_holdout = True
    bpy.context.view_layer.update()
    mpp, ss = T.MPP, T.SS
    top_z = h + 6.0
    span_ = (fw + fd) * .7071 + 9.0
    cw = int(math.ceil(span_ / mpp))
    sp, cp = math.sin(math.radians(T.PITCH)), math.cos(math.radians(T.PITCH))
    ch = int(math.ceil((top_z * cp + (fw + fd) * .7071 * sp + 8.0) / mpp))
    anchor = int(math.ceil(((fw + fd) * .3536 * sp + 4.0) / mpp))
    T.corner_camera(cw, ch, anchor)
    a, col, nv, hh = C.render_frame(sc, tmp)
    if T.CLOSE_ONLY[0]:                  # close.py draws the close view: colour alone, three times finer
        return T.CLOSE_ONLY[0]("%s+%s%s" % (base, style, "" if tuple(slots) == SLOTS else "." + "_".join(slots)), a, col, nv, hh, T.ao_pass(b, sc, tmp), cw, ch, anchor)
    saved = T.swap_pass(b, True)
    C.set_mode(0)
    sc.render.filepath = tmp
    bpy.ops.render.render(write_still=True)
    g = C.read_exr(tmp)
    T.restore(saved)
    glow = g[..., 0] / np.maximum(a, 1e-6)
    ao = T.ao_pass(b, sc, tmp)[..., 0] / np.maximum(a, 1e-6)
    col = col * (.45 + .55 * np.clip(ao, 0, 1))[..., None]
    ac = a.reshape(ch, ss, cw, ss).mean(axis=(1, 3))
    cc, nn, hb, gl = C.lin_to_srgb(C.box(col, a)), C.box(nv, a), C.box(hh, a), np.clip(C.box(glow, a), 0, 1)
    solid = ac >= .45
    ys, xs = np.nonzero(solid)
    y0, y1, x0, x1 = int(ys.min()), int(ys.max()) + 1, int(xs.min()), int(xs.max()) + 1
    rgba = np.zeros((ch, cw, 4), np.uint8)
    rgba[..., :3] = (np.clip(cc, 0, 1) * 255 + .5).astype(np.uint8)
    rgba[..., 3] = np.where(solid, 255, 0)
    nl = nn[..., :2] / np.maximum(np.linalg.norm(nn, axis=2, keepdims=True)[..., :1], 1e-6)
    nh = np.zeros((ch, cw, 4), np.uint8)
    nh[..., 0] = np.clip((nl[..., 0] * .5 + .5) * 255 + .5, 0, 255)
    nh[..., 1] = np.clip((nl[..., 1] * .5 + .5) * 255 + .5, 0, 255)
    nh[..., 2] = np.clip(hb * 255 + .5, 0, 255)
    nh[..., 3] = np.clip(255 - gl * 255 + .5, 0, 255)
    out = {"name": "%s+%s%s" % (base, style, "" if tuple(slots) == SLOTS else "." + "_".join(slots)), "whole": whole, "real_h": h, "col": rgba[y0:y1, x0:x1], "nh": nh[y0:y1, x0:x1], "of": base, "slot": "_".join(slots), "style": style,
           "anchor": [cw / 2.0 - x0, ch - anchor - y0], "h": top_z, "fw": fw, "fd": fd,
           "edge": int(solid[0].sum() + solid[:, 0].sum() + solid[:, -1].sum() + solid[-1].sum())}
    if whole and not top:
        return out
    if not whole:
        for ob in under:
            ob.hide_render = True
    n = int(math.ceil((max(fw, fd) + 9.0) / T.TOP_MPP / 4.0)) * 4
    T.top_camera(n)
    C.set_mode(2)
    sc.render.filepath = tmp
    sc.render.resolution_x = sc.render.resolution_y = n * 2
    bpy.ops.render.render(write_still=True)
    t = C.read_exr(tmp)
    ta = t[..., 3]
    th = (t[..., 0] / np.maximum(ta, 1e-6)).reshape(n, 2, n, 2).max(axis=(1, 3))
    ta = ta.reshape(n, 2, n, 2).mean(axis=(1, 3))
    hbi = np.zeros((n, n, 4), np.uint8)
    hbi[..., 0] = np.clip(th * 255 + .5, 0, 255)
    hbi[..., 3] = np.where(ta > .4, 255, 0)
    out["top"], out["top_n"] = hbi[::-1], n
    return out


def main():
    args = C.script_args()
    if "--pack" in args:
        return pack(args[0], args[args.index("--pack") + 1], args[args.index("--only") + 1].split(",") if "--only" in args else None)
    sheet = "--sheet" in args
    args = [a for a in args if a != "--sheet"]
    out = args[0]
    os.makedirs(out, exist_ok=True)
    want = args[1].split(",") if len(args) > 1 else ["%s+%s" % (b, s) for b in SHAPE for s in STYLES if not (s == "dune" and "gable" in SHAPE[b]) and s in SHAPE[b].get("only", STYLES)]
    C.SS = T.SS
    sc = C.reset()
    tmp = "/tmp/layers_%d.exr" % os.getpid()
    for w in want:
        base, rest = w.split("+")
        style, _, slot = rest.partition(".")
        if sheet:
            c = make(base, style, SLOTS if style in STYLES else (), sc, tmp, whole=True, top=False)      # ("+plain" = the base alone)
            np.savez_compressed(os.path.join(out, w + ".sheet.npz"), col=c["col"], nh=c["nh"])      # (nh to light it by)
            print(w, c["col"].shape, "edge", c["edge"], flush=True)
            continue
        # "town_hab+forest" = the whole look as one picture over its base (a base you can walk into keeps its own picture and
        # its room; one without is drawn together with its look); "town_hab+forest.roof" = that layer alone, to mix
        c = make(base, style, (slot,) if slot else SLOTS, sc, tmp, whole=not slot and base not in T.INSIDE)
        np.savez_compressed(os.path.join(out, c["name"] + ".npz"), col=c.pop("col"), nh=c.pop("nh"), top=c.pop("top"), meta=json.dumps(c))
        print(c["name"], "edge", c["edge"], flush=True)


GAIN = {"dune": .80}      # white plaster burns out in this game's midday sun


def pack(cells_dir, out, only=None):
    """python3 layers.py <cells dir> --pack <game>/pixel/looks [--only salt]: one atlas per style (each rides in a pack of its
    own, fetched only where it stands) and looks.json. --only leaves the other styles there as they are"""
    os.makedirs(os.path.join(out, "top"), exist_ok=True)
    by = {}
    for f in sorted(os.listdir(cells_dir)):
        if f.endswith(".npz") and ".sheet." not in f:
            z = np.load(os.path.join(cells_dir, f))
            c = json.loads(str(z["meta"]))
            c.update(col=z["col"], nh=z["nh"], top=z["top"])
            if only is None or c["style"] in only:
                by.setdefault(c["style"], []).append(c)
    pieces, atlases = {}, {}
    if only is not None:
        was = json.load(open(os.path.join(out, "looks.json")))
        pieces = {k: v for k, v in was["pieces"].items() if v["style"] not in only}
        atlases = {k: v for k, v in was["atlases"].items() if k[5:] not in only}
    for style, cells in by.items():
        pos, col, nh, W, H = T._atlas(cells)
        H = max(y + c["col"].shape[0] for c, (x, y) in ((c, pos[c["name"]]) for c in cells))
        H = -(-H // 4) * 4
        col, nh = T._atlas_bleed()(col[:H], nh[:H])
        g = GAIN.get(style, 1.0)
        col[..., :3] = np.clip(col[..., :3] * g + .5, 0, 255).astype(np.uint8)
        at = "look_" + style
        Image.fromarray(col).save(os.path.join(out, at + "_col.png"), optimize=True)
        Image.fromarray(nh).save(os.path.join(out, at + "_nh.png"), optimize=True)
        atlases[at] = {"col": "res://pixel/looks/%s_col.png" % at, "nh": "res://pixel/looks/%s_nh.png" % at, "size": [W, H], "pack": at}
        for c in cells:
            fn = c["name"].replace("+", "_").replace(".", "_") + "_hb.png"
            Image.fromarray(c["top"]).save(os.path.join(out, "top", fn), optimize=True)
            h, w = c["col"].shape[:2]
            pieces[c["name"]] = {
                "kind": c.get("kind") or ("building" if c["whole"] else "layer"), "biomes": [style], "tech": "frontier", "wear": "worn", "mechanics": ["building"] if c["whole"] else c.get("mech", []),
                "sway": 0.0, "size_m": [round(w * T.MPP, 2), round(h * T.MPP, 2)], "height_m": T.RANGE, "real_height_m": round(c["real_h"], 2),
                "footprint_r": round(c.get("r", 0.0), 2), "footprint_m": [c["fw"], c["fd"]], "tint_slots": [], "states": {}, "m_per_px": T.MPP, "glow": True,
                "anchor": [round(c["anchor"][0], 1), round(c["anchor"][1], 1)], "source": "blender/pixel_town/layers.py", "atlas": at,
                "rect": [*pos[c["name"]], w, h], "of": c["of"], "style": style,
                "top": {"img": "res://pixel/looks/top/" + fn, "range": T.RANGE, "size": [c["top_n"] * T.TOP_MPP] * 2}}
        print(at, W, "x", H, len(cells))
    json.dump({"atlases": atlases, "pieces": pieces}, open(os.path.join(out, "looks.json"), "w"), indent=1)


if __name__ == "__main__":
    main()
