"""City street parts (Anchorhold's Old Market first): walls that have been patched for a hundred years, and everything people
hang on them. Every part takes a dice (rng), so no two bays are alike; a building is a list of storeys made of bays.

Kit    = Batch (pixel_town/layers.py) whose "glow*" paints are lamps, screens and lit windows
Face   = one outside wall seen by the camera ("S" or "W"): t along it, out in front of it, z up
"""
import math
import os
import random
import sys

import bpy  # noqa: F401 (first: it brings mathutils)
from mathutils import Vector, noise

HERE = os.path.dirname(os.path.abspath(__file__))
for p in ("pixel_critters", "pixel_town", "pixel_ships"):
    q = os.path.join(HERE, "..", p)
    if q not in sys.path:
        sys.path.insert(0, q)
import layers as L  # noqa: E402

tone = L.tone
BRICK = (0.60, 0.40, 0.29)
MORTAR = (0.44, 0.33, 0.26)
DARK = (0.13, 0.11, 0.11)
IRON = (0.27, 0.25, 0.25)
RUST = (0.47, 0.28, 0.18)
TIN = (0.53, 0.52, 0.49)
WOOD = (0.44, 0.32, 0.22)
PALE = (0.70, 0.62, 0.50)
CLOTHS = [(0.62, 0.24, 0.18), (0.20, 0.42, 0.44), (0.72, 0.52, 0.26), (0.36, 0.40, 0.30), (0.42, 0.28, 0.36), (0.74, 0.66, 0.52), (0.28, 0.33, 0.46)]
LAMP = (1.0, 0.72, 0.38)
WALLS = {"ochre": (0.72, 0.54, 0.34), "rose": (0.68, 0.45, 0.36), "sand": (0.74, 0.62, 0.46), "teal": (0.42, 0.53, 0.49), "bone": (0.72, 0.67, 0.57), "clay": (0.62, 0.42, 0.29), "blue": (0.44, 0.50, 0.55)}


class Kit(L.Batch):
    def done(self, grads={}):
        import bpy
        before = set(bpy.data.objects)
        super().done(grads)
        for o in bpy.data.objects:
            if o not in before and o.name.startswith("glow"):
                self.b.glow.append(o)

    def pick(self, rng, name, rgb, ks=(0.82, 0.92, 1.0, 1.1)):
        return L.shades(rng, name, rgb, ks)

    def cyl(self, key, rgb, c, r, h, n=14):
        self.rod(key, rgb, c, (c[0], c[1], c[2] + h), r, r, n)

    def wire(self, a, c, sag=.5, r=.03, key="wire", rgb=(0.12, 0.11, 0.12), n=9):
        a, c = Vector(a), Vector(c)
        p = [a.lerp(c, i / n) - Vector((0, 0, sag * 4 * (i / n) * (1 - i / n))) for i in range(n + 1)]
        for u, v in zip(p, p[1:]):
            self.rod(key, rgb, u, v, r, r, 4)
        return p


class At:
    """the same kit with its ground somewhere else"""
    def __init__(self, k, x, y, z):
        self.k, self.o = k, (x, y, z)

    def _p(self, c):
        return (c[0] + self.o[0], c[1] + self.o[1], c[2] + self.o[2])

    def blob(self, key, rgb, c, *a, **q):
        self.k.blob(key, rgb, self._p(c), *a, **q)

    def rod(self, key, rgb, a, c, *b, **q):
        self.k.rod(key, rgb, self._p(a), self._p(c), *b, **q)


class Face:
    def __init__(self, k, face, x0, y0, x1, y1):
        self.k, self.f, self.w = k, face, (x0, y0, x1, y1)
        self.a, self.e = (x0, x1) if face == "S" else (y0, y1)
        self.yaw = 0.0 if face == "S" else math.pi / 2

    def at(self, t, out, z):
        x0, y0, x1, y1 = self.w
        return (t, y0 - out, z) if self.f == "S" else (x0 - out, t, z)

    def box(self, key, rgb, t, out, z, s, tilt=0.0, roll=0.0):
        """s = along the wall, out of it, up. tilt leans its top outwards, roll turns it in the wall's plane"""
        g = 1 if self.f == "S" else -1
        self.k.box(key, rgb, self.at(t, out, z), s if self.f == "S" else (s[1], s[0], s[2]), (tilt, roll, 0) if self.f == "S" else (roll * g, -tilt, 0))

    def rod(self, key, rgb, a, c, r, n=6):
        self.k.rod(key, rgb, self.at(*a), self.at(*c), r, r, n)


# ------------------------------------------------------------------ the wall itself
def skin(F, rng, z0, z1, rgb, name, holes, worn=.5):
    """plaster over brick: uneven, repaired in other tones, fallen off in places so the bricks show"""
    seed = rng.uniform(0, 99)
    a, e = F.a, F.e
    F.box("mort", MORTAR, (a + e) / 2, -.03, (z0 + z1) / 2, (e - a, .1, z1 - z0))

    def gone(t, z):                                  # > 0 where the plaster is off
        v = noise.noise(Vector((t * .42, z * .55, seed))) + .45 * noise.noise(Vector((t * 1.4, z * 1.6, seed + 9)))
        low = max(0.0, .55 - (z - z0) * .5) if z0 < 1 else 0.0
        return v + low * .55 - (.62 - worn * .5)
    nz = max(2, int((z1 - z0) / .15))
    for i in range(nz):
        z = z0 + (i + .5) * (z1 - z0) / nz
        t = a - (.2 if i % 2 else 0.0)
        while t < e:
            c = t + .2
            if a + .1 < c < e - .1 and gone(c, z) > -.07:
                key, col = F.k.pick(rng, "brk", BRICK, (.66, .8, .94, 1.06, 1.18))
                F.box(key, col, c, .015 + rng.uniform(-.012, .02), z, (.37, .1, (z1 - z0) / nz - .035))
            t += .4
    n, m = max(2, int((e - a) / .16)), max(2, int((z1 - z0) / .16))

    def sheet(u, v):
        t, z = a + (e - a) * u, z0 + (z1 - z0) * v
        return F.at(t, .075 + .028 * noise.noise(Vector((t * .8, z * .8, seed + 4))) + .02 * noise.noise(Vector((t * 3, z * 3, seed))), z)
    F.k.patch(name, rgb, sheet, lambda u, v: -gone(a + (e - a) * u, z0 + (z1 - z0) * v), n, m)
    # repairs: squares of newer or older plaster, a tin sheet nailed over a crack
    for _ in range(int((e - a) * (z1 - z0) / 11)):
        w, h = rng.uniform(.5, 1.7), rng.uniform(.4, 1.3)
        t, z = rng.uniform(a + w / 2 + .1, e - w / 2 - .1), rng.uniform(z0 + h / 2 + .1, max(z0 + h / 2 + .11, z1 - h / 2 - .1))
        if any(p < t + w / 2 and q > t - w / 2 and bo < z + h / 2 and tp > z - h / 2 for p, q, bo, tp in holes):
            continue
        if rng.random() < .24:
            tin(F, rng, t, z, w, h)
        else:
            c = rng.choice([tone(rgb, .8), tone(rgb, 1.13), (0.55, 0.51, 0.46), tone(rgb, .9)])
            F.box("fix%d" % int(sum(c) * 100), c, t, .085, z, (w, .05, h), 0, rng.uniform(-.05, .05))
            F.box("fix%d" % int(sum(c) * 100), c, t + rng.uniform(-.3, .3) * w, .083, z - h * .4, (w * .5, .05, h * .5), 0, rng.uniform(-.2, .2))
    # a long crack
    for _ in range(int((e - a) / 7) + 1):
        t, z = rng.uniform(a + .5, e - .5), z1 - .1
        while z > z0 + .5 and rng.random() < .93:
            t2, z2 = t + rng.uniform(-.22, .22), z - rng.uniform(.15, .35)
            if not any(p < t2 < q and bo < z2 < tp for p, q, bo, tp in holes):
                F.rod("crack", tone(rgb, .42), (t, .085, z), (t2, .085, z2), .022, 4)
            t, z = t2, z2


def tin(F, rng, t, z, w, h, out=.1, col=None):
    key, c = F.k.pick(rng, "tin", col or rng.choice([TIN, RUST, (0.38, 0.45, 0.44)]), (.8, .95, 1.08))
    r = rng.uniform(-.06, .06)
    n = max(2, int(w / .17))
    for i in range(n):
        F.box(key + "abc"[i % 2], tone(c, 1.0 if i % 2 else .82), t - w / 2 + (i + .5) * w / n, out + .02 * (i % 2), z, (w / n, .03, h), 0, r)


def soot(F, t, z, w, h, k=.5, key="soot"):
    """a dark run under something that drips: thin tongues"""
    n = max(2, int(w / .1))
    for i in range(n):
        q = noise.noise(Vector((t * 7 + i * .9, z, 3))) * .5 + .5
        F.box(key, (0.25, 0.19, 0.16), t - w / 2 + (i + .5) * w / n, .098, z - h * q / 2, (w / n * .8, .02, h * q))


# ------------------------------------------------------------------ what is in it
def window(F, rng, t, z, w=1.15, h=1.35, kind=None):
    k = kind or rng.choices(["shut", "half", "open", "board", "bars", "lit"], [2.4, 2.6, 2, 1, 1.6, 2.4])[0]
    F.box("dark", DARK, t, .05, z, (w, .12, h))
    F.box("lintel", tone(PALE, .82), t, .14, z + h / 2 + .1, (w + .36, .22, .16))
    F.box("lintel", tone(PALE, .72), t, .2, z - h / 2 - .06, (w + .3, .34, .1))
    soot(F, t, z - h / 2 - .1, w * .9, rng.uniform(.4, 1.0))
    if k == "lit":
        F.box("glow_win", (0.86, 0.62, 0.36), t, .112, z, (w - .1, .02, h - .1))
        c = rng.choice(CLOTHS)
        F.box("cl_cur%d" % int(sum(c) * 90), c, t - w * .28, .13, z, (w * .34, .03, h - .08))
    if k == "board":
        for i in range(4):
            key, c = F.k.pick(rng, "plank", WOOD, (.7, .9, 1.1))
            F.box(key, c, t, .15, z - h / 2 + (i + .5) * h / 4, (w + .2, .06, h / 4 - .07), 0, rng.uniform(-.09, .09))
        return
    for q in (-1, 1):
        F.box("fr", IRON, t + q * (w / 2 - .03), .13, z, (.07, .08, h))
    F.box("fr", IRON, t, .13, z, (.06, .07, h))
    F.box("fr", IRON, t, .13, z + h * .12, (w, .07, .06))
    if k in ("shut", "half", "open"):
        col = rng.choice([(0.24, 0.40, 0.40), (0.46, 0.30, 0.20), (0.36, 0.42, 0.34), (0.50, 0.42, 0.30)])
        key = "sh%d" % int(sum(col) * 90)
        for q in (-1, 1):
            if k == "shut" or k == "half" and q < 0:
                F.box(key, col, t + q * w / 4, .19, z, (w / 2 - .03, .06, h))
                for i in range(6):
                    F.box(key + "d", tone(col, .7), t + q * w / 4, .225, z - h / 2 + (i + .5) * h / 6, (w / 2 - .16, .02, .06))
            elif rng.random() < .88:
                F.box(key, col, t + q * (w * .75 + .02), .17, z - (.12 if rng.random() < .25 else 0), (w / 2 - .02, .07, h), 0, rng.choice([0, 0, 0, .13 * q]))
                for i in range(6):
                    F.box(key + "d", tone(col, .7), t + q * (w * .75 + .02), .21, z - h / 2 + (i + .5) * h / 6, (w / 2 - .16, .02, .06))
    if k == "bars":
        for i in range(5):
            F.rod("fr", IRON, (t - w / 2 + (i + .5) * w / 5, .24, z - h / 2), (t - w / 2 + (i + .5) * w / 5, .24, z + h / 2), .025, 4)
    if rng.random() < .3:                                       # a pot or a tin on the sill
        for i in range(rng.randint(1, 3)):
            plant(F.k, rng, *F.at(t - w * .3 + i * .33, .24, z - h / 2 - .02), .12)


def plant(k, rng, x, y, z, r=.2, dry=.3):
    c = rng.choice([(0.58, 0.32, 0.22), (0.42, 0.44, 0.42), (0.62, 0.52, 0.34)])
    k.rod("pot%d" % int(c[0] * 99), c, (x, y, z), (x, y, z + r * 1.3), r * .6, r * .8, 8)
    g = (0.52, 0.44, 0.26) if rng.random() < dry else rng.choice([(0.30, 0.42, 0.20), (0.24, 0.36, 0.22), (0.40, 0.46, 0.24)])
    for i in range(6):
        a = rng.uniform(0, 6.28)
        k.blob("leaf%d%d" % (int(g[1] * 99), i % 3), tone(g, (.75, 1, 1.2)[i % 3]), (x + math.cos(a) * r * .6, y + math.sin(a) * r * .6, z + r * (1.6 + rng.random())), (r * 1.1, r * 1.1, r * 1.3), i, .3, 6)


def cooler(F, rng, t, z, s=1.0):
    F.box("cool", tone(TIN, rng.choice([.86, 1.0, 1.1])), t, .38, z, (.86 * s, .52, .6 * s))
    F.box("vent", DARK, t - .1 * s, .645, z, (.46 * s, .02, .42 * s))
    for i in range(4):
        F.box("ribs", tone(TIN, .7), t - .1 * s, .66, z - .16 * s + i * .11 * s, (.46 * s, .02, .03))
    for q in (-.3, .3):
        F.rod("fr", IRON, (t + q, .1, z - .55 * s), (t + q, .6, z - .3 * s), .03, 4)
    F.rod("pipe_s", (0.36, 0.34, 0.33), (t + .35 * s, .3, z - .3 * s), (t + .38 * s, .12, z - 1.2 * s), .03, 4)
    soot(F, t, z - .35 * s, .8 * s, 1.3)


def pipe(F, rng, t, z0, z1, r=.075, col=None):
    key, c = F.k.pick(rng, "pipe", col or rng.choice([RUST, TIN, (0.34, 0.37, 0.37)]))
    F.rod(key, c, (t, .2, z0), (t, .2, z1), r, 8)
    z = z0 + .4
    while z < z1:
        F.box("fr", IRON, t, .16, z, (.26, .2, .07))
        z += 1.55
    if rng.random() < .6:
        F.rod(key, c, (t, .2, z0 + .1), (t, .5, z0), r, 8)


def cables(F, rng, z, n=4, a=None, e=None):
    """a bundle stapled along the wall, sagging between its hooks, with a meter box where it goes in"""
    a, e = F.a if a is None else a, F.e if e is None else e
    pts = [a]
    while pts[-1] < e - 1.5:
        pts.append(min(pts[-1] + rng.uniform(1.6, 3.0), e))
    for i in range(n):
        o = .14 + .035 * (i % 3)
        zz = z + .06 * i
        for p, q in zip(pts, pts[1:]):
            F.k.wire(F.at(p, o, zz), F.at(q, o, zz + rng.uniform(-.05, .05)), rng.uniform(.06, .3), .022, "wire%d" % (i % 3), [(0.12, 0.11, 0.12), (0.34, 0.16, 0.12), (0.20, 0.24, 0.25)][i % 3], 5)
    for p in pts[1:-1]:
        if rng.random() < .5:
            F.box("meter", tone(TIN, .8), p, .2, z - .22, (.34, .2, .46))
            F.rod("wire0", (0.12, 0.11, 0.12), (p, .2, z - .45), (p + .1, .16, z - 1.3), .025, 4)


def balcony(F, rng, t, z, w=2.2, d=1.05):
    F.box("slab", tone(PALE, .72), t, d / 2, z - .08, (w, d, .16))
    F.box("slab_e", tone(PALE, .5), t, d / 2, z - .18, (w - .2, d - .1, .06))
    for q in (-1, 1):
        F.rod("fr", IRON, (t + q * w * .4, .06, z - .75), (t + q * w * .4, d - .15, z - .16), .045, 5)
    style = rng.randrange(3)
    if style == 2:                                                  # closed in with sheets
        for i in range(int(w / .55)):
            tin(F, rng, t - w / 2 + (i + .5) * .55, z + .5, .52, .95, d)
    else:
        n = int(w / (.17 if style else .24))
        for i in range(n + 1):
            F.rod("rail", IRON, (t - w / 2 + i * w / n, d, z), (t - w / 2 + i * w / n, d, z + .95), .02, 4)
        for i in range(4):
            for q in (-1, 1):
                F.rod("rail", IRON, (t + q * w / 2, .1 + i * d / 4, z), (t + q * w / 2, .1 + i * d / 4, z + .95), .02, 4)
    F.rod("rail", IRON, (t - w / 2, d, z + .96), (t + w / 2, d, z + .96), .035, 5)
    for q in (-1, 1):
        F.rod("rail", IRON, (t + q * w / 2, 0, z + .96), (t + q * w / 2, d, z + .96), .035, 5)
    if rng.random() < .75:                                          # a rug or washing over the rail
        c = rng.choice(CLOTHS)
        u = rng.uniform(-w * .25, w * .25)
        F.box("cl_rug%d" % int(sum(c) * 90), c, t + u, d + .05, z + .55, (rng.uniform(.6, 1.0), .05, .85))
        F.box("cl_rug%db" % int(sum(c) * 90), tone(c, 1.35), t + u, d + .08, z + .45, (.5, .02, .1))
    for i in range(rng.randint(1, 3)):
        u = t + rng.uniform(-w * .4, w * .4)
        if rng.random() < .5:
            plant(F.k, rng, *F.at(u, d * .6, z), rng.uniform(.16, .28))
        else:
            c = rng.choice([WOOD, (0.30, 0.42, 0.48), RUST])
            F.box("crt%d" % int(sum(c) * 90), c, u, d * .5, z + .2, (.44, .4, .4), 0, 0)


def laundry(k, rng, a, c, sag=.3, heavy=.85):
    p = k.wire(a, c, sag, .018, "wire0")
    L_ = (Vector(c) - Vector(a)).length
    d = (Vector(c) - Vector(a)).normalized()
    s = .3
    while s < L_ - .5:
        w, h = rng.uniform(.35, .95), rng.uniform(.5, 1.05)
        if rng.random() < heavy:
            i = s / L_
            z = a[2] + (c[2] - a[2]) * i - sag * 4 * i * (1 - i)
            q = Vector(a) + (Vector(c) - Vector(a)) * i
            col = rng.choice(CLOTHS + [(0.74, 0.70, 0.62), (0.70, 0.66, 0.58)])
            key = "cl_w%d" % int(sum(col) * 90)
            e = rng.uniform(0, 9)
            f = lambda u, v, q=q, d=d, w=w, h=h, z=z, e=e: Vector((q.x, q.y, z)) + d * w * u + Vector((-d.y, d.x, 0)) * .08 * math.sin(u * 7 + e) * v - Vector((0, 0, h * v))  # noqa: E731
            k.grid(key, col, f, 6, 3)
        s += w + rng.uniform(.06, .3)
    return p


def awning(F, rng, t, z, w, d=1.7, drop=.55, col=None, seed=0):
    """cloth over a frame: striped, patched, one corner given up"""
    c1 = col or rng.choice(CLOTHS)
    c2 = rng.choice([(0.74, 0.66, 0.52), tone(c1, .72)])
    n = max(3, int(w / .55))
    lost = rng.randrange(n) if rng.random() < .5 else -1
    for i in range(n):
        if i == lost:
            continue
        u0, u1 = t - w / 2 + i * w / n, t - w / 2 + (i + 1) * w / n
        c = c1 if i % 2 else c2
        if rng.random() < .16:
            c = rng.choice(CLOTHS)
        end = d * rng.uniform(.94, 1.05)
        f = lambda u, v, u0=u0, u1=u1, end=end, i=i: F.at(u0 + (u1 - u0) * u, .1 + end * v, z - drop * v - .16 * math.sin(v * math.pi) - .04 * math.sin(u * math.pi) + .02 * math.sin(i * 2.1 + v * 5))  # noqa: E731
        F.k.grid("cl_a%d" % int(sum(c) * 90), c, f, 4, 8)
        F.box("cl_a%d" % int(sum(c) * 90), c, (u0 + u1) / 2, .1 + end, z - drop - .12, (w / n - .02, .03, rng.uniform(.16, .3)))
    for q in (-1, 1):
        F.rod("fr", IRON, (t + q * w / 2, .1, z - drop - .55), (t + q * w / 2, d, z - drop - .02), .03, 5)
    F.rod("fr", IRON, (t - w / 2, d, z - drop - .02), (t + w / 2, d, z - drop - .02), .03, 5)


def sign(F, rng, t, z, w, h, glow=False, out=.18, col=None):
    """a painted board (marks, not letters)"""
    c = col or rng.choice([(0.20, 0.34, 0.36), (0.52, 0.22, 0.16), (0.66, 0.50, 0.28), (0.22, 0.22, 0.26)])
    ink = (0.86, 0.76, 0.56) if sum(c) < 1.3 else (0.24, 0.18, 0.16)
    F.box("sg%d" % int(sum(c) * 90), c, t, out, z, (w, .08, h))
    F.box("fr", IRON, t, out - .03, z, (w + .1, .06, h + .1))
    x = t - w / 2 + .14
    while x < t + w / 2 - .16:
        g = rng.uniform(.1, .3)
        for _ in range(rng.randint(1, 3)):
            hh = rng.choice([.09, h * .5, h * .35])
            F.box(("glow_sg" if glow else "ink%d" % int(ink[0] * 99)), LAMP if glow else ink, x + g / 2, out + .05, z + rng.uniform(-.24, .24) * h, (g if hh < .1 else .08, .02, hh))
        x += g + .1


def shutter(F, rng, t, w=2.6, h=2.5, z=.0, up=0.0, col=None):
    """a roller shutter: dented, painted over, rusty at the foot. up = how far it is open"""
    c = col or rng.choice([(0.30, 0.42, 0.42), (0.48, 0.36, 0.26), TIN, (0.42, 0.28, 0.24)])
    F.box("dark", DARK, t, .05, z + h / 2, (w, .14, h))
    F.box("fr", IRON, t, .2, z + h + .16, (w + .3, .36, .36))
    for q in (-1, 1):
        F.box("fr", IRON, t + q * (w / 2 + .06), .13, z + h / 2, (.14, .2, h))
    n = int(h * (1 - up) / .125)
    for i in range(n):
        key, q = F.k.pick(rng, "rl%d" % int(sum(c) * 90), c, (.88, .97, 1.05))
        zz = z + h - (i + .5) * .125
        F.box(key + "ab"[i % 2], tone(q, 1.0 if i % 2 else .78), t, .13 + (.015 if i % 2 else 0), zz, (w, .05, .12))
    if up < .3:
        for _ in range(rng.randint(2, 5)):                            # paint over paint
            q = rng.choice(CLOTHS)
            u, v = rng.uniform(-w * .38, w * .38), rng.uniform(.4, h * (1 - up) - .3)
            F.box("tag%d" % int(sum(q) * 90), q, t + u, .165, z + v, (rng.uniform(.15, .7), .02, rng.uniform(.07, .4)), 0, rng.uniform(-.5, .5))


def door(F, rng, t, z=0.0, w=1.0, h=2.2, col=None, step=.18, lamp=True):
    c = col or rng.choice([(0.24, 0.38, 0.38), (0.46, 0.28, 0.18), (0.32, 0.30, 0.28)])
    key = "dr%d" % int(sum(c) * 90)
    F.box("lintel", tone(PALE, .8), t, .12, z + h / 2 + step / 2 + .06, (w + .4, .2, h + .16 + step))
    F.box(key, c, t, .2, z + step + h / 2, (w, .1, h))
    for zz, hh in ((.32, .7), (1.25, .95)):
        F.box(key + "d", tone(c, .7), t, .255, z + step + zz + hh / 2 - .1, (w * .66, .02, hh * .85))
    F.box("knob", (0.66, 0.52, 0.28), t + w * .36, .29, z + step + 1.02, (.07, .1, .12))
    if step:
        F.box("stp", tone(PALE, .62), t, .42, z + step / 2, (w + .6, .8, step))
    if lamp:
        F.box("fr", IRON, t + w / 2 + .34, .22, z + step + 2.05, (.18, .26, .1))
        F.box("glow_l", LAMP, t + w / 2 + .34, .24, z + step + 1.92, (.15, .17, .18))


def posters(F, rng, t, z, n=5, w=1.6):
    for i in range(n):
        c = rng.choice(CLOTHS + [PALE, PALE, (0.62, 0.58, 0.50)])
        pw, ph = rng.uniform(.3, .5), rng.uniform(.42, .68)
        x, y = t + rng.uniform(-w / 2, w / 2), z + rng.uniform(-.35, .35)
        r = rng.uniform(-.12, .12)
        F.box("po%d" % int(sum(c) * 90), c, x, .105 + i * .006, y, (pw, .012, ph), 0, r)
        d = tone(c, .5) if sum(c) > 1.4 else tone(c, 1.6)
        F.box("po%d" % int(sum(d) * 90), d, x, .115 + i * .006, y + ph * .2, (pw * .7, .012, ph * .22), 0, r)
        F.box("po%d" % int(sum(d) * 90), d, x - pw * .1, .115 + i * .006, y - ph * .22, (pw * .5, .012, .05), 0, r)


def drift(F, rng, z=0.0, holes=(), col=(0.60, 0.44, 0.31), hi=.3):
    """dirt and sand swept against the foot of the wall, with scraps in it"""
    seed = rng.uniform(0, 99)

    def f(u, v):
        t = F.a - .15 + (F.e - F.a + .3) * u
        h = max(0, hi * (.45 + noise.noise(Vector((t * .7, seed, 0)))))
        for p, q in holes:
            h *= min(1, max(0, max(p - t, t - q) / .5))
        return F.at(t, .06 + v * (.25 + h * 2.2), h * (1 - v) ** 1.5 + .012)
    F.k.grid("dirt", col, f, max(12, int((F.e - F.a) * 4)), 5)
    t = F.a
    while t < F.e:
        t += rng.uniform(.25, 1.3)
        if not any(p - .2 < t < q + .2 for p, q in holes) and t < F.e:
            c = rng.choice([PALE, TIN, RUST, (0.35, 0.25, 0.2), CLOTHS[1], CLOTHS[0]])
            F.box("lit%d" % int(sum(c) * 90), tone(c, .9), t, rng.uniform(.2, .7), .05, (rng.uniform(.08, .3), rng.uniform(.08, .22), .07), 0, rng.uniform(-.3, .3))


def sacks(k, rng, x, y, n=6, z=0.0, r=.75):
    for i in range(n):
        a = rng.uniform(0, 6.28)
        d = r * math.sqrt(rng.random()) * (1 if i < n * .7 else .4)
        s = rng.uniform(.42, .7)
        c = rng.choice([(0.17, 0.17, 0.19), (0.23, 0.25, 0.27), (0.17, 0.17, 0.19), (0.50, 0.42, 0.30), (0.26, 0.34, 0.36)])
        key = "sk%d" % int(sum(c) * 90)
        zz = z + s * .38 + (0 if i < n * .7 else .42)
        k.blob(key, c, (x + math.cos(a) * d, y + math.sin(a) * d, zz), (s, s * .9, s * .85), i * 3.3 + x, .35, 9)
        k.rod(key, c, (x + math.cos(a) * d, y + math.sin(a) * d, zz + s * .36), (x + math.cos(a) * d + .04, y + math.sin(a) * d, zz + s * .55), .06, .1, 5)


def crate(k, rng, x, y, z=0.0, s=.6, h=None, rot=None, rgb=None):
    h = h or s * .8
    key, c = k.pick(rng, "crate%d" % int((rgb or WOOD)[2] * 99), rgb or WOOD)
    rot = rng.uniform(-.3, .3) if rot is None else rot
    k.box("dark", DARK, (x, y, z + h / 2), (s * .92, s * .92, h * .9), (0, 0, rot))
    for i in range(3):
        zz = z + (i + .5) * h / 3
        for q in (-1, 1):
            k.box(key, c, (x - math.sin(rot) * q * s / 2, y + math.cos(rot) * q * s / 2, zz), (s, .05, h / 3 - .05), (0, 0, rot))
            k.box(key, tone(c, .85), (x + math.cos(rot) * q * s / 2, y + math.sin(rot) * q * s / 2, zz), (.05, s, h / 3 - .05), (0, 0, rot))


def drum(k, rng, x, y, z=0.0, r=.3, h=.88, rgb=None, lying=False):
    c = rgb or rng.choice([RUST, (0.24, 0.38, 0.42), (0.60, 0.44, 0.22), (0.36, 0.38, 0.36)])
    key = "dru%d" % int(sum(c) * 90)
    if lying:
        a = rng.uniform(0, 3.1)
        d = Vector((math.cos(a), math.sin(a), 0))
        k.rod(key, c, Vector((x, y, z + r)) - d * h / 2, Vector((x, y, z + r)) + d * h / 2, r, r, 14)
        return
    k.cyl(key, c, (x, y, z), r, h)
    for q in (.02, .33, .66, .95):
        k.cyl(key + "r", tone(c, .74), (x, y, z + h * q), r * 1.05, .045)
    k.cyl("dark", DARK, (x, y, z + h * .98), r * .84, .03)


# ------------------------------------------------------------------ roofs
def roof(k, rng, x0, y0, x1, y1, z, rgb, full=1.0, hut=True, par=.75, tank=True, shack=None):
    """a flat roof people live on: parapet, patched felt, puddle rings, tanks, aerials, coops, washing"""
    W, D = x1 - x0, y1 - y0
    k.box("rf", (0.47, 0.39, 0.32), ((x0 + x1) / 2, (y0 + y1) / 2, z - .06), (W, D, .14))
    for i in range(int(W * D / 5)):                                    # felt, tar, tin, old carpet
        w, d = rng.uniform(.8, 2.8), rng.uniform(.7, 2.2)
        c = rng.choice([(0.38, 0.33, 0.30), (0.52, 0.43, 0.34), (0.31, 0.28, 0.28), (0.56, 0.48, 0.38), (0.42, 0.33, 0.27)])
        k.box("felt%d" % int(sum(c) * 90), c, (rng.uniform(x0 + w / 2, x1 - w / 2), rng.uniform(y0 + d / 2, y1 - d / 2), z + .012 + i * .0006), (w, d, .012), (0, 0, rng.choice([0, 0, rng.uniform(-.2, .2)])))
    for x, y, w, d in (((x0 + x1) / 2, y0 + .15, W, .3), (x0 + .15, (y0 + y1) / 2, .3, D), ((x0 + x1) / 2, y1 - .15, W, .3), (x1 - .15, (y0 + y1) / 2, .3, D)):
        L_ = max(w, d)
        n = max(2, int(L_ / 1.1))
        for i in range(n):                                             # each length worn to its own height
            q = -L_ / 2 + (i + .5) * L_ / n
            h = par * rng.uniform(.86, 1.06) * (.45 if rng.random() < .07 else 1)
            key, c = k.pick(rng, "par", rgb, (.86, .95, 1.03))
            p = (x + (q if w > d else 0), y + (q if d > w else 0))
            k.box(key, c, (*p, z + h / 2), (L_ / n if w > d else .3, L_ / n if d > w else .3, h))
            k.box("cope", tone(PALE, rng.choice([.7, .8, .88])), (*p, z + h + .03), (L_ / n - .02 if w > d else .4, L_ / n - .02 if d > w else .4, .08))
    spots = [(x0 + .9 + (i + .5) * (W - 1.8) / max(1, int(W / 2.6)), y0 + .9 + (j + .5) * (D - 1.8) / max(1, int(D / 2.6))) for i in range(max(1, int(W / 2.6))) for j in range(max(1, int(D / 2.6)))]
    rng.shuffle(spots)
    if hut and spots:                                                  # the stair head
        x, y = (x1 - 2.0, y1 - 1.9) if hut is True else (x0 + (x1 - x0) * hut[0], y0 + (y1 - y0) * hut[1])
        k.box("hut", tone(rgb, .92), (x, y, z + 1.2), (2.4, 2.4, 2.4))
        F = Face(k, "S", x - 1.2, y - 1.2, x + 1.2, y + 1.2)
        G = Face(k, "W", x - 1.2, y - 1.2, x + 1.2, y + 1.2)
        skin(F, rng, z, z + 2.4, tone(rgb, .95), "hutp", [], .4)
        skin(G, rng, z, z + 2.4, tone(rgb, .95), "hutp", [], .4)
        door(F, rng, x - .3, z, .85, 2.0, None, 0, False)
        hat = rng.randrange(4)
        if hat == 0:
            k.box("tinr", RUST, (x, y - .1, z + 2.5), (2.8, 2.9, .08), (.05, 0, 0))
        elif hat == 1:
            k.blob("hutd", tone(rgb, 1.02), (x, y, z + 2.4), (2.5, 2.5, 1.9), 1, .02, 16)
        elif hat == 2:
            k.box("felt9", (0.36, 0.31, 0.29), (x, y, z + 2.42), (2.5, 2.5, .1))
            roof_thing(k, rng, "vent", x, y, z + 2.45)
        else:
            for j in range(9):
                key, c = k.pick(rng, "tin_h", (0.38, 0.45, 0.44), (.8, .95, 1.08))
                k.box(key, c, (x - 1.35 + j * .34, y - .1, z + 2.55 + .015 * (j % 2)), (.35, 2.9, .04), (.12, 0, 0))
        spots = [s for s in spots if abs(s[0] - x) > 2.1 or abs(s[1] - y) > 2.1]
    if shack:                                                          # someone built a room up here out of what there was
        sx, sy, sw, sd = shack
        cx, cy, h = x0 + W * sx, y0 + D * sy, 2.5
        q = (cx - sw / 2, cy - sd / 2, cx + sw / 2, cy + sd / 2)
        k.box("shk", (0.36, 0.29, 0.25), (cx, cy, z + h / 2), (sw, sd, h))
        for face in "SW":
            F = Face(k, face, *q)
            t = F.a
            while t < F.e - .05:
                w = min(rng.uniform(.5, 1.3), F.e - t)
                if rng.random() < .55:
                    tin(F, rng, t + w / 2, z + h / 2, w, h, .04)
                else:
                    for j in range(max(1, int(w / .2))):
                        key, c = k.pick(rng, "plank", WOOD, (.7, .85, 1.0, 1.15))
                        F.box(key, c, t + (j + .5) * w / max(1, int(w / .2)), .05, z + h / 2, (w / max(1, int(w / .2)) - .02, .05, h))
                t += w
            n = max(1, int((F.e - F.a) / 2.2))
            for j in range(n):
                u = F.a + (j + .5) * (F.e - F.a) / n
                if face == "S" and j == 0:
                    door(F, rng, u, z, .85, 1.95, None, 0, True)
                else:
                    window(F, rng, u, z + 1.4, .9, .8, rng.choice(["lit", "bars", "half"]))
        for j in range(int(sw / .5) + 1):
            key, c = k.pick(rng, "tin_h", rng.choice([RUST, TIN, (0.38, 0.45, 0.44)]), (.8, .95, 1.08))
            k.box(key, c, (cx - sw / 2 + j * .5, cy - .15, z + h + .18 + .02 * (j % 2)), (.53, sd + .7, .05), (.09, 0, rng.uniform(-.03, .03)))
        for j in range(4):
            k.blob("stone", tone(MORTAR, 1.2), (cx + rng.uniform(-.4, .4) * sw, cy + rng.uniform(-.35, .35) * sd, z + h + .3), (.35, .3, .22), j, .3, 6)
        spots = [s for s in spots if abs(s[0] - cx) > sw / 2 + .7 or abs(s[1] - cy) > sd / 2 + .7]
    kinds = (["tank"] if tank else []) + ["aerial", "coop", "junk", "wash", "solar", "vent", "bed", "junk", "plants", "dish", "drums", "tarp", "vent", "aerial"]
    for i, (x, y) in enumerate(spots[:max(1, int(len(spots) * full))]):
        roof_thing(k, rng, kinds[i % len(kinds)], x, y, z, x0, x1)


def roof_thing(k, rng, what, x, y, z, x0=None, x1=None):
    if what == "tank":
        r, h = rng.uniform(.62, .85), rng.uniform(1.2, 1.6)
        c = rng.choice([(0.26, 0.30, 0.32), (0.62, 0.50, 0.32), RUST])
        for a, b in ((-1, -1), (1, -1), (-1, 1), (1, 1)):
            k.rod("fr", IRON, (x + a * r * .75, y + b * r * .75, z), (x + a * r * .65, y + b * r * .65, z + .9), .05, n=5)
        k.box("fr", IRON, (x, y, z + .9), (r * 1.9, r * 1.9, .08))
        key = "tk%d" % int(sum(c) * 90)
        k.cyl(key, c, (x, y, z + .94), r, h, 18)
        for q in (.2, .5, .8):
            k.cyl(key + "r", tone(c, .75), (x, y, z + .94 + h * q), r * 1.03, .05, 18)
        k.blob(key, tone(c, 1.1), (x, y, z + .94 + h), (r * 2, r * 2, .4), 1, .02, 14)
        k.rod("pipe_s", RUST, (x - r, y - r * .5, z), (x - r, y - r * .5, z + 1.2), .045, n=6)
    elif what == "aerial":
        h = rng.uniform(2.2, 3.8)
        k.rod("fr", IRON, (x, y, z), (x + rng.uniform(-.15, .15), y, z + h), .035, n=5)
        for i in range(5):
            zz, w = z + h * (.62 + i * .08), .75 - i * .11
            k.rod("fr", IRON, (x - w / 2, y + w / 3, zz), (x + w / 2, y - w / 3, zz), .02, n=4)
        for a in (0, 2.1, 4.2):
            k.rod("wire0", (0.12, 0.11, 0.12), (x, y, z + h * .7), (x + math.cos(a) * 1.0, y + math.sin(a) * 1.0, z), .014, n=4)
    elif what == "coop":
        for i in range(3):
            key, c = k.pick(rng, "plank", WOOD)
            k.box(key, c, (x + (i - 1) * .62, y, z + .75), (.58, .8, 1.1))
            k.box("dark", DARK, (x + (i - 1) * .62, y - .41, z + .85), (.4, .03, .55))
            for j in range(4):
                k.box("rail", IRON, (x + (i - 1) * .62 - .15 + j * .1, y - .43, z + .85), (.02, .02, .55))
        k.box("tinr", TIN, (x, y, z + 1.36), (2.0, 1.1, .06), (.12, 0, 0))
    elif what in ("junk", "drums"):
        for i in range(rng.randint(3, 6)):
            u, v = x + rng.uniform(-.9, .9), y + rng.uniform(-.8, .8)
            q = rng.random()
            if what == "drums" or q < .25:
                drum(k, rng, u, v, z, .28, .8, None, rng.random() < .2)
            elif q < .6:
                crate(k, rng, u, v, z, rng.uniform(.4, .7))
            elif q < .8:
                k.box("tinr2", tone(TIN, .8), (u, v, z + .4), (.9, .05, .9), (.5, 0, rng.uniform(0, 3)))
            else:
                for j in range(3):
                    k.rod("tyre", (0.16, 0.15, 0.15), (u, v, z + j * .2), (u, v, z + j * .2 + .18), .34, n=14)
    elif what == "wash":
        for q in (-1.1, 1.1):
            k.rod("pole", WOOD, (x + q, y - q * .5, z), (x + q, y - q * .5, z + 1.95), .04, n=5)
        laundry(k, rng, (x - 1.1, y + .55, z + 1.9), (x + 1.1, y - .55, z + 1.9), .12)
    elif what == "solar":
        k.box("panel", (0.17, 0.20, 0.27), (x, y, z + .62), (1.7, 1.0, .05), (.55, 0, 0))
        for i in range(1, 4):
            k.box("tin_l", TIN, (x - .85 + i * .425, y - .02, z + .65), (.03, 1.0, .05), (.55, 0, 0))
        for q in (-.7, .7):
            k.rod("fr", IRON, (x + q, y + .4, z), (x + q, y + .4, z + .85), .03, n=4)
    elif what == "vent":
        for i in range(rng.randint(2, 4)):
            u, v, h = x + rng.uniform(-.8, .8), y + rng.uniform(-.7, .7), rng.uniform(.6, 1.5)
            k.cyl("pipe_v", tone(TIN, .8), (u, v, z), .13, h, 9)
            k.cyl("pipe_v", tone(TIN, .8), (u, v, z + h + .07), .24, .1, 9)
        k.box("cool", TIN, (x, y + .3, z + .35), (1.0, .8, .7))
        k.box("vent", DARK, (x, y - .11, z + .38), (.7, .02, .4))
    elif what == "bed":
        k.box("fr", IRON, (x, y, z + .3), (1.0, 2.0, .06))
        c = rng.choice(CLOTHS)
        k.blob("cl_m%d" % int(sum(c) * 90), c, (x, y, z + .42), (1.05, 2.0, .34), 2, .08, 10)
        k.blob("cl_p", (0.74, 0.70, 0.62), (x, y + .75, z + .58), (.7, .4, .22), 1, .1, 8)
    elif what == "plants":
        for i in range(6):
            plant(k, rng, x + (i % 3 - 1) * .6, y + (i // 3) * .55 - .3, z, rng.uniform(.18, .3))
    elif what == "dish":
        k.rod("fr", IRON, (x, y, z), (x, y, z + .8), .05, n=5)
        n = Vector((-.6, -.6, .55)).normalized()
        c = Vector((x, y, z + 1.05))
        k.rod("dish", tone(PALE, .95), c, c + n * .1, .4, .72, 18)
        k.rod("dish_i", tone(PALE, .72), c + n * .101, c + n * .103, .66, .66, 18)
        k.rod("fr", IRON, c, c + n * .75, .025, n=4)
    elif what == "tarp":
        c = rng.choice(CLOTHS)
        P = [(x - 1.2, y - 1.0, z + 1.7), (x + 1.2, y - 1.0, z + 1.85), (x + 1.2, y + 1.0, z + 2.05), (x - 1.2, y + 1.0, z + 1.9)]
        for p in P:
            k.rod("pole", WOOD, (p[0], p[1], z), p, .04, n=5)
        L.cloth(k, "cl_t%d" % int(sum(c) * 90), c, *P, sag=.3, seed=x)
        k.box("cl_t%db" % int(sum(c) * 90), tone(c, .75), (x, y, z + .2), (1.4, .8, .3))


# ------------------------------------------------------------------ one storey of an outside wall
class Mute:
    """a kit that draws nothing but throws the same dice, so what comes after looks as it did"""
    pick = Kit.pick

    def __getattr__(self, n):
        return lambda *a, **q: None


def storey(k, rng, S, i, only=None):
    """storey i of building S (dict): both faces the camera sees. S: w (x0,y0,x1,y1), z [floors ..], col, bays {(face, i): [kinds]}"""
    x0, y0, x1, y1 = S["w"]
    z0, z1 = S["z"][i], S["z"][i + 1]
    if only is None:
        k.box("mort", MORTAR, ((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), (x1 - x0 - .1, y1 - y0 - .1, z1 - z0))
    ahead = []
    for face in "SW":
        ahead.append((face, k, rng, S["bays"].get((face, i))))
        if i == 0 and face in S.get("plain", ""):        # a wall on an alley: nothing stands out of it, the alley's own things lean there
            n = max(1, round((S["w"][2] - S["w"][0] if face == "S" else S["w"][3] - S["w"][1]) / 3.1))
            r2 = random.Random(S["seed"] * 7 + ord(face))
            ahead[-1] = (face, Mute(), rng, S["bays"].get((face, i)))
            ahead.append((face, k, r2, [r2.choice(["high", "wall", "high", "patch"]) for _ in range(n)]))
    for face, k, rng, want in ahead:
        F = Face(k, face, *S["w"])
        L_ = F.e - F.a
        n = max(1, round(L_ / 3.1))
        if want is None:
            want = rng.choices(["win", "win2", "balc", "cool", "blank", "board"], [4, 1.5, 2.6, 2.2, .7, .6], k=n) if i else rng.choices(["shutter", "door", "shop", "win", "posters"], [2, 1, 2, 1, 1], k=n)
        n = len(want)
        c = S["col"] if isinstance(S["col"][0], float) else S["col"][i % len(S["col"])]
        holes, todo = [], []
        for j, w in enumerate(want):
            t = F.a + (j + .5) * L_ / n
            zz = z0 + 1.55
            if w in ("win", "cool", "board"):
                holes.append((t - .75, t + .75, zz - .85, zz + .85))
            elif w == "win2":
                holes.append((t - 1.35, t + 1.35, zz - .85, zz + .85))
            elif w == "balc":
                holes.append((t - .7, t + .7, z0, z0 + 2.4))
            elif w in ("shutter", "shop", "gate"):
                holes.append((t - 1.5, t + 1.5, z0, z0 + 2.95))
            elif w in ("door", "way"):
                holes.append((t - 1.0, t + 1.0, z0, z0 + 2.75))
            elif w == "hatch":
                holes.append((t - 1.2, t + 1.2, z0 + .95, z0 + 2.3))
            todo.append((w, t, zz))
        skin(F, rng, z0, z1, c, "pl%d" % int(sum(c) * 300), holes, S.get("worn", .5))
        for w, t, zz in todo:
            bay(F, rng, S, w, t, z0, zz, i)
        # the ledge between the storeys, chipped
        if i:
            t = F.a
            while t < F.e:
                w = min(rng.uniform(.8, 1.8), F.e - t)
                if rng.random() > .08:
                    F.box("ledge", tone(PALE, .74), t + w / 2, .13, z0 - .02, (w - .03, .22, .15))
                t += w
            cables(F, rng, z0 + .22 + (.1 if face == "W" else 0), rng.randint(2, 4))
        else:
            drift(F, rng, 0, [(p, q) for p, q, bo, _ in holes if bo < .3], hi=.34)
        for _ in range(rng.randint(1, 2)):
            t = rng.uniform(F.a + .4, F.e - .4)
            if not any(p - .1 < t < q + .1 for p, q, _, _ in holes):
                pipe(F, rng, t, z0 + (.1 if i == 0 else 0), z1)


def bay(F, rng, S, w, t, z0, zz, i):
    if w == "win":
        window(F, rng, t, zz)
        if rng.random() < .3:
            awning(F, rng, t, zz + 1.05, 1.5, .7, .4)
    elif w == "high":                                                 # a small barred window too high to look in at
        window(F, rng, t, z0 + 2.45, .8, .5, "bars")
        soot(F, t + .3, z0 + 2.0, .5, 1.2)
    elif w == "patch":                                                # a door somebody bricked up
        F.box("lintel", tone(PALE, .7), t, .1, 2.28, (1.4, .12, .16))
        for j in range(13):
            for q in range(3):
                key, c = F.k.pick(rng, "brk", BRICK, (.6, .72, .86, .98))
                F.box(key, c, t - .36 + q * .37 + (.09 if j % 2 else -.03), .09, .1 + j * .165, (.34, .07, .14), 0, rng.uniform(-.02, .02))
    elif w == "win2":
        window(F, rng, t - .68, zz)
        window(F, rng, t + .68, zz)
    elif w == "board":
        window(F, rng, t, zz, kind="board")
    elif w == "cool":
        window(F, rng, t, zz + .15, 1.1, 1.0)
        cooler(F, rng, t + rng.uniform(-.1, .1), zz - .85, .92)
    elif w == "balc":
        door(F, rng, t, z0, .95, 2.1, None, 0, rng.random() < .4)
        balcony(F, rng, t, z0 + .02, rng.uniform(1.9, 2.5))
        if rng.random() < .55:
            laundry(F.k, rng, F.at(t - 1.2, 1.0, z0 + 2.45), F.at(t + 1.2, 1.0, z0 + 2.4), .1, .8)
        elif rng.random() < .5:
            awning(F, rng, t, z0 + 2.75, 2.2, 1.15, .4)
    elif w == "shutter":
        shutter(F, rng, t, 2.5, 2.45, .02, rng.choice([0, 0, .12]))
        sign(F, rng, t, z0 + 3.05, 2.3, .42)
    elif w == "shop":
        shop(F, rng, t)
    elif w == "gate":
        shutter(F, rng, t, 2.9, 2.6, .02, .82)
    elif w == "door":
        door(F, rng, t)
        if rng.random() < .6:
            awning(F, rng, t, z0 + 2.95, 1.7, 1.0, .35)
    elif w == "way":
        F.box("lintel", tone(PALE, .8), t, .12, 1.32, (1.95, .2, 2.65))
        F.box("glow_way", (0.62, 0.40, 0.22), t, .225, 1.28, (1.45, .02, 2.2))
        F.box("dark", DARK, t, .23, 2.1, (1.45, .02, .6))
        for j in range(9):                                            # strings of beads and cloth in the doorway
            c = rng.choice(CLOTHS)
            F.box("cl_b%d" % int(sum(c) * 90), c, t - .66 + j * .165, .26, 1.75 + rng.uniform(-.1, .1), (.05, .03, rng.uniform(.7, 1.2)))
        F.box("stp", tone(PALE, .62), t, .5, .06, (2.1, 1.0, .12))
        for q in (-1.25, 1.25):                                       # a lantern each side
            F.rod("fr", IRON, (t + q, .1, 2.5), (t + q, .45, 2.5), .03, 5)
            F.k.blob("glow_ln", (0.92, 0.42, 0.24), F.at(t + q, .45, 2.2), (.4, .4, .52), 1, .02, 10)
        awning(F, rng, t, 3.05, 2.4, 1.3, .35, CLOTHS[0])
        sign(F, rng, t, 3.32, 2.6, .42, True, .3, (0.22, 0.20, 0.24))
    elif w == "hatch":                                                # the kitchen's window on the street
        F.box("glow_ht", (0.90, 0.60, 0.32), t, .1, 1.6, (2.2, .03, 1.1))
        for j in range(4):
            F.k.rod("tinr2", tone(TIN, .8), F.at(t - .8 + j * .5, .16, 1.3), F.at(t - .8 + j * .5, .16, 1.5), .15, .17, 9)
        F.box("plank0", tone(WOOD, .9), t, .4, 1.02, (2.5, .6, .1))
        for j in range(5):
            F.k.rod("pot%d" % j, CLOTHS[j], F.at(t - 1 + j * .5, .5, 1.07), F.at(t - 1 + j * .5, .5, 1.17), .08, .12, 8)
        for q in (-.8, 0, .8):
            F.k.cyl("stool", (0.46, 0.24, 0.18), F.at(t + q, 1.0, 0), .19, .62, 10)
        awning(F, rng, t, 2.75, 2.7, 1.4, .4, CLOTHS[2])
        F.k.rod("tin_v", tone(TIN, .75), F.at(t + 1.3, .3, 2.0), F.at(t + 1.3, .3, 3.4), .16, .16, 9)
    elif w == "posters":
        posters(F, rng, t, z0 + 1.6, 9, 2.0)
        if rng.random() < .5:
            window(F, rng, t, z0 + 2.5, .9, .5, "bars")


def shop(F, rng, t, w=2.7, col=None):
    """an open front with goods spilling out of it, lit from inside"""
    F.box("dark", (0.20, 0.15, 0.13), t, .03, 1.3, (w, .14, 2.5))
    for zz in (.95, 1.5, 2.05):
        F.box("plank1", WOOD, t, .13, zz, (w - .1, .1, .05))
        x = t - w / 2 + .15
        while x < t + w / 2 - .2:
            s = rng.uniform(.14, .32)
            c = rng.choice(CLOTHS + [TIN, PALE, RUST])
            F.box("gd%d" % int(sum(c) * 90), c, x + s / 2, .15, zz + .16, (s * .88, .14, rng.uniform(.16, .36)))
            x += s + .02
    F.box("glow_in", LAMP, t, .12, 2.42, (w * .6, .1, .07))
    F.box("plank0", tone(WOOD, .8), t, .5, .4, (w, .7, .78))
    for i in range(int(w / .45)):                                   # trays on the counter
        c = rng.choice([(0.70, 0.34, 0.18), (0.66, 0.54, 0.24), (0.40, 0.44, 0.22), (0.50, 0.24, 0.20), (0.76, 0.64, 0.44)])
        x = t - w / 2 + (i + .5) * .45
        F.box("plank2", tone(WOOD, 1.1), x, .52, .82, (.42, .6, .08))
        for j in range(5):
            F.k.blob("fr%d" % int(sum(c) * 90), tone(c, rng.choice([.85, 1, 1.12])), F.at(x + rng.uniform(-.13, .13), .52 + rng.uniform(-.2, .2), .9), (.17, .17, .15), j, .1, 6)
    awning(F, rng, t, 2.95, w + .5, 1.9, .5, col)
    for q in (-1, 1):
        F.rod("fr", IRON, (t + q * (w / 2 + .25), 1.85, 0), (t + q * (w / 2 + .25), 1.85, 2.45), .035, 5)
    sign(F, rng, t, 3.2, 2.0, .36, rng.random() < .5)


def building(k, rng, S):
    for i in range(len(S["z"]) - 1):
        storey(k, rng, S, i)
    x0, y0, x1, y1 = S["w"]
    roof(k, rng, x0, y0, x1, y1, S["z"][-1], S["col"] if isinstance(S["col"][0], float) else S["col"][-1], S.get("full", 1.0), S.get("hut", True), shack=S.get("shack"))
    if S.get("drape", True):                                      # wires and washing off the front
        F = Face(k, "S", x0, y0, x1, y1)
        for _ in range(int((x1 - x0) / 5)):
            a = rng.uniform(x0 + .5, x1 - 3)
            z = rng.uniform(4.5, S["z"][-1] - .3) if S["z"][-1] > 5 else S["z"][-1] - .2
            k.wire(F.at(a, .15, z), F.at(a + rng.uniform(1.5, 3), .15, z - rng.uniform(.3, 1.4)), .35, .025)
