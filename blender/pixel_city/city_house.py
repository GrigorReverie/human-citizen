"""The Low Kettle: the first city house you can walk from cellar to top. One plan makes the outside, one cutaway picture a storey
(each with the storeys under it seen from the street) and the floor maps, so what looks open is open.

Levels: c cellar, 0 noodle bar, 1 clinic, 2 rooms. House metres: x east, y north, z up, round the middle of its ground."""
import math
import random

import city_parts as P
from city_parts import Face, tone, CLOTHS, IRON, WOOD, PALE, TIN, RUST, DARK, LAMP

W2, D2, T = 8.0, 6.0, .35
FL = {"c": -2.9, "0": .18, "1": 3.5, "2": 6.8}
ORDER = ["c", "0", "1", "2"]
TOP = 9.9
HOUSE = dict(w=(-W2, -D2, W2, D2), z=[0, 3.5, 6.8, TOP], col=((0.60, 0.40, 0.28), P.WALLS["ochre"], P.WALLS["ochre"]), seed=7, worn=.62, hut=(.72, .78), shack=(.25, .62, 4.6, 3.4),
             bays={("S", 0): ["posters", "way", "hatch", "win", "shutter"], ("S", 1): ["balc", "win", "win2", "cool", "balc"], ("S", 2): ["win", "balc", "cool", "win", "win2"],
                   ("W", 0): ["posters", "win", "door"], ("W", 1): ["cool", "board", "win"], ("W", 2): ["win", "balc", "cool"]})
DOOR = (-3.2, 1.45)                                       # middle, width
Y0, Y1 = 4.45, 5.65                                       # the strip the stairs lie in, along the back wall
STAIRS = {"down": ("c", "0", -5.4, -.6), "up1": ("0", "1", 1.4, 6.2), "up2": ("1", "2", -4.6, .2)}      # lower, upper, west end, east end
UPHILL = {"down": 1, "up1": 1, "up2": 1}                 # which way it climbs (+1 = east)


def stair_z(n, x):
    a, b, x0, x1 = STAIRS[n]
    k = min(1.0, max(0.0, (x - x0) / (x1 - x0)))
    if UPHILL[n] < 0:
        k = 1 - k
    return FL[a] + (FL[b] - FL[a]) * k


class Room:
    """furniture for one storey: what is put down also stands in the floor map"""
    def __init__(self, k, rng, z, name):
        self.k, self.r, self.z, self.n = k, rng, z, name
        self.blocks, self.lamps = [], []

    def bl(self, x0, y0, x1, y1):
        self.blocks.append((min(x0, x1), min(y0, y1), max(x0, x1), max(y0, y1)))

    def box(self, key, rgb, x, y, z, s, rot=0.0):
        self.k.box(key, rgb, (x, y, self.z + z), s, (0, 0, rot))

    def shelf(self, x, y, w, h=1.9, d=.42, side="S", full=.85, cols=None):
        """against the back wall (S) or the right wall (W); crammed"""
        k, r = self.k, self.r
        n = max(2, round(h / .46))
        for i in range(n + 1):
            z = .06 + i * (h - .1) / n
            self.box("plank1", WOOD, x, y, z, (w, d, .045) if side == "S" else (d, w, .045))
            if i == n and r.random() < .3:
                break
            u = -w / 2 + .04
            while u < w / 2 - .1:
                s, hh = r.uniform(.1, .36), r.uniform(.1, .38)
                if r.random() < full:
                    c = r.choice(cols or CLOTHS + [TIN, PALE, RUST, (0.3, 0.3, 0.32)])
                    c = tone(c, r.choice([.8, 1, 1.12]))
                    q = u + s / 2
                    dd = r.uniform(.2, .36)
                    self.box("it%d" % int(sum(c) * 60), c, x + (q if side == "S" else r.uniform(-.03, .03)), y + (r.uniform(-.03, .03) if side == "S" else q), z + hh / 2 + .02,
                             (s * .88, dd, hh) if side == "S" else (dd, s * .88, hh), r.uniform(-.1, .1))
                u += s
        for q in (-1, 1):
            self.box("plank0", tone(WOOD, .75), x + (q * w / 2 if side == "S" else 0), y + (0 if side == "S" else q * w / 2), h / 2, (.05, d, h) if side == "S" else (d, .05, h))
        self.bl(*((x - w / 2, y - d / 2, x + w / 2, y + d / 2) if side == "S" else (x - d / 2, y - w / 2, x + d / 2, y + w / 2)))

    def table(self, x, y, r=.45, sq=False, seats=3, stuff=True):
        k, g = self.k, self.r
        if sq:
            self.box("plank2", tone(WOOD, 1.05), x, y, .74, (r * 2, r * 1.6, .06))
            for a in (-1, 1):
                for b in (-1, 1):
                    self.box("plank0", tone(WOOD, .7), x + a * (r - .07), y + b * (r * .8 - .07), .36, (.07, .07, .72))
        else:
            k.cyl("plank2", tone(WOOD, 1.05), (x, y, self.z + .71), r, .06, 16)
            k.cyl("fr", IRON, (x, y, self.z), .06, .72, 8)
            k.cyl("fr", IRON, (x, y, self.z), .24, .05, 10)
        if stuff:
            for i in range(g.randint(2, 5)):
                a, d = g.uniform(0, 6.28), g.uniform(.05, r * .7)
                c = g.choice(CLOTHS + [PALE, TIN])
                p = (x + math.cos(a) * d, y + math.sin(a) * d * .8, self.z + .77)
                k.rod("bw%d" % int(sum(c) * 90), c, p, (p[0], p[1], p[2] + g.choice([.06, .09, .22])), g.uniform(.05, .11), g.uniform(.05, .12), 8)
        self.bl(x - r, y - r, x + r, y + r)
        for i in range(seats):
            a = i / max(1, seats) * 6.28 + g.uniform(-.3, .3) + .8
            self.stool(x + math.cos(a) * (r + .33), y + math.sin(a) * (r + .33))

    def stool(self, x, y, h=.46, block=False):
        c = self.r.choice([(0.46, 0.24, 0.18), (0.24, 0.36, 0.36), WOOD, (0.50, 0.42, 0.28)])
        self.k.cyl("st%d" % int(sum(c) * 90), c, (x, y, self.z + h - .05), .17, .07, 10)
        for i in range(3):
            a = i * 2.09
            self.k.rod("fr", IRON, (x + math.cos(a) * .15, y + math.sin(a) * .15, self.z), (x + math.cos(a) * .1, y + math.sin(a) * .1, self.z + h - .03), .018, n=4)
        if block:
            self.bl(x - .15, y - .15, x + .15, y + .15)

    def counter(self, x0, y0, x1, y1, h=1.02, c=None, top=None):
        c = c or (0.36, 0.25, 0.19)
        w, d = x1 - x0, y1 - y0
        self.box("ctr%d" % int(sum(c) * 90), c, (x0 + x1) / 2, (y0 + y1) / 2, h / 2, (w, d, h))
        n = int(max(w, d) / .42)
        for i in range(n):                                   # boards, some kicked in
            key, cc = self.k.pick(self.r, "cb%d" % int(sum(c) * 90), tone(c, 1.15), (.8, .95, 1.1))
            q = (i + .5) / n
            if w > d:
                self.box(key, cc, x0 + w * q, y0 - .02, h / 2, (w / n - .04, .05, h - .1))
            else:
                self.box(key, cc, x0 - .02, y0 + d * q, h / 2, (.05, d / n - .04, h - .1))
        self.box("ctop", top or (0.56, 0.44, 0.31), (x0 + x1) / 2, (y0 + y1) / 2, h + .03, (w + .14, d + .14, .07))
        self.bl(x0, y0, x1, y1)

    def clutter(self, x0, y0, x1, y1, z, n):
        """small things on a top"""
        for i in range(n):
            x, y = self.r.uniform(x0, x1), self.r.uniform(y0, y1)
            c = self.r.choice(CLOTHS + [PALE, TIN, RUST, (0.24, 0.25, 0.28)])
            q = self.r.random()
            if q < .45:
                h = self.r.uniform(.08, .32)
                self.k.rod("bw%d" % int(sum(c) * 90), c, (x, y, self.z + z), (x, y, self.z + z + h), self.r.uniform(.04, .1), self.r.uniform(.04, .1), 8)
            else:
                self.box("it%d" % int(sum(c) * 60), c, x, y, z + .06, (self.r.uniform(.1, .36), self.r.uniform(.1, .28), self.r.uniform(.04, .2)), self.r.uniform(0, 3))

    def bed(self, x, y, c=None, along="y"):
        c = c or self.r.choice(CLOTHS)
        s = (.95, 1.95) if along == "y" else (1.95, .95)
        self.box("fr", IRON, x, y, .26, (*s, .06))
        for a in (-1, 1):
            for b in (-1, 1):
                self.box("fr", IRON, x + a * (s[0] / 2 - .04), y + b * (s[1] / 2 - .04), .3, (.05, .05, .6))
        self.k.blob("mat", (0.62, 0.56, 0.46), (x, y, self.z + .38), (s[0], s[1], .3), 3, .05, 12)
        self.k.blob("cl_bl%d" % int(sum(c) * 90), c, (x + (.0 if along == "y" else -.25), y - (.25 if along == "y" else 0), self.z + .45), (s[0] * 1.05, s[1] * .7, .32) if along == "y" else (s[0] * .7, s[1] * 1.05, .32), x + y, .16, 12)
        self.k.blob("cl_p", (0.72, 0.68, 0.60), (x + (0 if along == "y" else .72), y + (.72 if along == "y" else 0), self.z + .52), (.6, .36, .18) if along == "y" else (.36, .6, .18), 1, .1, 8)
        self.bl(x - s[0] / 2, y - s[1] / 2, x + s[0] / 2, y + s[1] / 2)

    def hang(self, x, y, z=2.15, s=1.0, col=LAMP, shade=(0.30, 0.34, 0.33)):
        self.k.rod("wire0", (0.12, 0.11, 0.12), (x, y, self.z + z), (x, y, self.z + 2.9), .015, n=4)
        self.k.rod("shd", shade, (x, y, self.z + z), (x, y, self.z + z + .16), .2, .06, 10)
        self.k.cyl("glow_h", col, (x, y, self.z + z - .05), .1, .06, 8)
        self.lamps.append([round(x, 2), round(y, 2), round(z - .3, 2), s, *col])

    def rug(self, x, y, w, d, c=None):
        c = c or self.r.choice(CLOTHS)
        self.box("cl_r%d" % int(sum(c) * 90), c, x, y, .02, (w, d, .02), self.r.uniform(-.05, .05))
        self.box("cl_r%db" % int(sum(c) * 90), tone(c, .7), x, y, .032, (w - .25, d - .25, .006))
        # woven bands across both ends, a row of small lozenges down the middle, thin where people walk
        k, along = int(sum(c) * 90), d >= w
        n, m = (d, w) if along else (w, d)
        at = lambda u, v: (x + v, y + u) if along else (x + u, y + v)      # noqa: E731
        size = lambda u, v: (v, u, .006) if along else (u, v, .006)        # noqa: E731
        for e in (-1, 1):
            for i, (t, wd) in enumerate(((1.3, .07), (.5, .05), (1.18, .04))):
                self.box("cl_r%de%d" % (k, i), tone(c, t), *at(e * (n / 2 - .24 - i * .13), 0), .037, size(wd, m - .3))
        u = -n / 2 + .8
        while u < n / 2 - .75:
            self.box("cl_r%dl" % k, tone(c, 1.22), *at(u, 0), .037, size(.17, .17), math.pi / 4)
            self.box("cl_r%dk" % k, tone(c, .55), *at(u, 0), .041, size(.07, .07), math.pi / 4)
            u += .36
        self.box("cl_r%dw" % k, tone(c, .84), *at(self.r.uniform(-.2, .2) * n, self.r.uniform(-.2, .2) * m), .044, size(.5, .22), self.r.uniform(-.3, .3))

    def low(self, x0, y0, x1, y1, h=.85, c=None):
        """an inside wall, cut low"""
        c = c or (0.58, 0.47, 0.35)
        self.box("inw%d" % int(sum(c) * 90), c, (x0 + x1) / 2, (y0 + y1) / 2, h / 2, (max(.14, x1 - x0), max(.14, y1 - y0), h))
        self.box("cut", (0.34, 0.27, 0.23), (x0 + x1) / 2, (y0 + y1) / 2, h + .01, (max(.15, x1 - x0 + .01), max(.15, y1 - y0 + .01), .03))
        self.bl(x0 - .07 * (x1 == x0), y0 - .07 * (y1 == y0), x1 + .07 * (x1 == x0), y1 + .07 * (y1 == y0))

    def litter(self, n, x0=-7.4, y0=-5.4, x1=7.4, y1=4.2):
        for i in range(n):
            c = self.r.choice([PALE, TIN, (0.70, 0.64, 0.54), RUST, (0.3, 0.25, 0.22), CLOTHS[0]])
            self.box("lit%d" % int(sum(c) * 90), c, self.r.uniform(x0, x1), self.r.uniform(y0, y1), .02 + i * .0003, (self.r.uniform(.07, .26), self.r.uniform(.06, .2), .02), self.r.uniform(0, 3))

    def stain(self, n, x0=-7.4, y0=-5.4, x1=7.4, y1=4.2, c=(0.22, 0.16, 0.13)):
        for i in range(n):
            x, y, s = self.r.uniform(x0, x1), self.r.uniform(y0, y1), self.r.uniform(.2, .8)
            for j in range(5):
                a = self.r.uniform(0, 6.28)
                self.k.cyl("stn%d" % (j % 3), tone(c, 1 + .25 * (j % 3)), (x + math.cos(a) * s * .5, y + math.sin(a) * s * .4, self.z + .011 + i * .0004 + j * .0001), s * self.r.uniform(.2, .5), .002, 10)


def tiles(R, x0, y0, x1, y1, s, cols, lost=.06, under=(0.30, 0.23, 0.19), hole=None):
    k, r = R.k, R.r
    parts = [(x0, y0, x1, y1)] if hole is None else [(x0, y0, x1, hole[1]), (x0, hole[1], hole[0], y1), (hole[2], hole[1], x1, y1)]
    for a, b, c, d in parts:
        if c - a > .05 and d - b > .05:
            k.box("under", under, ((a + c) / 2, (b + d) / 2, R.z - .1), (c - a, d - b, .2))
    nx, ny = round((x1 - x0) / s[0]), round((y1 - y0) / s[1])
    for j in range(ny):
        for i in range(nx):
            x, y = x0 + (i + .5) * (x1 - x0) / nx, y0 + (j + .5) * (y1 - y0) / ny
            if s[0] > 2 * s[1]:
                x += (j % 3) * s[0] / 3
                if x > x1 - s[0] / 2:
                    x -= x1 - x0 - s[0] / 2
            if hole and hole[0] - s[0] / 2 < x < hole[2] + s[0] / 2 and y > hole[1] - s[1] / 2:
                continue
            if r.random() < lost:
                continue
            c = cols[(i + j) % len(cols)] if s[0] <= 2 * s[1] else r.choice(cols)
            key, c = k.pick(r, "tl%d" % int(sum(c) * 90), c, (.82, .92, 1.0, 1.06))
            k.box(key, c, (x, y, R.z), ((x1 - x0) / nx - .025, (y1 - y0) / ny - .02, .02), (0, 0, 0 if r.random() > .05 else .06))


def flight(k, rng, n, z_top=None):
    """the steps of one stair: worn planks between two stringers, a pipe for a rail"""
    a, b, x0, x1 = STAIRS[n]
    m = round((FL[b] - FL[a]) / .185)
    for i in range(m):
        x = x0 + (i + .5) * (x1 - x0) / m
        z = stair_z(n, x)
        if z_top is not None and z > z_top:
            continue
        key, c = k.pick(rng, "step", (0.50, 0.38, 0.27), (.8, .92, 1.05))
        k.box(key, c, (x, (Y0 + Y1) / 2, z), ((x1 - x0) / m + .06, Y1 - Y0 - .06, .06))
        k.box("riser", (0.25, 0.19, 0.16), (x - UPHILL[n] * (x1 - x0) / m / 2 + UPHILL[n] * .05, (Y0 + Y1) / 2, z - .1), (.03, Y1 - Y0 - .08, .18))
    for y in (Y0 + .02, Y1 - .04):
        f = 1 if z_top is None else min(1, (z_top - FL[a]) / (FL[b] - FL[a]))
        p, q = (x0, x0 + (x1 - x0) * f) if UPHILL[n] > 0 else (x1, x1 - (x1 - x0) * f)      # from its foot to where it is cut
        k.rod("plank0", tone(WOOD, .7), (p, y, stair_z(n, p) - .1), (q, y, stair_z(n, q) - .1), .08, n=5)


def rail(k, x0, x1, z, y=Y0, ends=()):
    n = max(1, round((x1 - x0) / .9))
    for i in range(n + 1):
        k.rod("fr", IRON, (x0 + (x1 - x0) * i / n, y, z), (x0 + (x1 - x0) * i / n, y, z + .85), .025, n=5)
    for h in (.45, .85):
        k.rod("fr", IRON, (x0, y, z + h), (x1, y, z + h), .025, n=5)
    for x in ends:
        k.rod("fr", IRON, (x, y, z + .85), (x, Y1, z + .85), .025, n=5)
        k.rod("fr", IRON, (x, (y + Y1) / 2, z), (x, (y + Y1) / 2, z + .85), .025, n=5)


def back_walls(k, rng, lv, rgb, dado=None, H=2.85):
    """the two far walls of a storey, seen from inside -> their faces"""
    z = FL[lv]
    a, b = W2 - T, D2 - T
    k.box("mort", P.MORTAR, (0, D2 - T / 2, z + H / 2), (2 * W2, T, H))
    k.box("mort", P.MORTAR, (W2 - T / 2, 0, z + H / 2), (T, 2 * D2, H))
    N, E = Face(k, "S", -a, b, a, D2), Face(k, "W", a, -b, W2, b)
    for F in (N, E):
        P.skin(F, rng, z, z + H, rgb, "ip%d" % int(sum(rgb) * 300), [], .42)
        if dado:
            F.box("dado", dado, (F.a + F.e) / 2, .05, z + .6, (F.e - F.a, .11, 1.2))
            F.box("dado2", tone(dado, .6), (F.a + F.e) / 2, .07, z + 1.22, (F.e - F.a, .12, .06))
        F.box("cut", (0.34, 0.27, 0.23), (F.a + F.e) / 2, -T / 2, z + H + .01, (F.e - F.a + 2 * T, T + .02, .04))
    return N, E


def stubs(k, z, h=.85, door=None):
    c = (0.55, 0.42, 0.32)
    for x0, y0, x1, y1 in ([(-W2, -D2, W2, -D2 + T)] if door is None else [(-W2, -D2, door[0] - door[1] / 2, -D2 + T), (door[0] + door[1] / 2, -D2, W2, -D2 + T)]) + [(-W2, -D2, -W2 + T, D2)]:
        k.box("stub", c, ((x0 + x1) / 2, (y0 + y1) / 2, z + h / 2), (x1 - x0, y1 - y0, h))
        k.box("cut", (0.34, 0.27, 0.23), ((x0 + x1) / 2, (y0 + y1) / 2, z + h + .01), (x1 - x0 + .02, y1 - y0 + .02, .03))


# ------------------------------------------------------------------ the four storeys
def f_bar(k, rng):
    R = Room(k, rng, FL["0"], "0")
    z = R.z
    tiles(R, -7.65, -5.65, 7.65, 5.65, (.46, .46), [(0.52, 0.41, 0.30), (0.36, 0.27, 0.23)], .05, hole=(-5.4, Y0, -.6))
    N, E = back_walls(k, rng, "0", (0.60, 0.38, 0.27), (0.24, 0.34, 0.33))
    flight(k, rng, "up1", z + 2.7)
    k.box("dark", DARK, (3.8, Y1 - .05, z + .7), (4.6, .1, 1.4))
    rail(k, 2.6, 5.6, z, ends=())
    flight(k, rng, "down")
    k.box("mort", P.MORTAR, (-3.0, D2 - T / 2, -1.4), (5.2, T, 3.0))
    k.box("und", (0.33, 0.25, 0.21), (-.55, (Y0 + Y1) / 2, -1.45), (.1, 1.2, 3.0))
    rail(k, -5.4, -.6, z, ends=(-5.4,))
    # kitchen in the right half behind a long counter
    R.counter(2.0, -5.3, 2.62, 1.9, 1.04)
    R.counter(2.62, 1.3, 5.6, 1.9, 1.04)
    for y in (-4.6, -3.7, -2.8, -1.9, -1.0, -.1, .8):
        R.stool(1.55, y, .66)
    for y in (-4.2, -2.6, -.6, .9):
        c = rng.choice([PALE, CLOTHS[1], CLOTHS[0]])
        k.rod("bw%d" % int(sum(c) * 90), c, (2.2, y, z + 1.08), (2.2, y, z + 1.18), .1, .16, 9)
        k.rod("soup", (0.62, 0.36, 0.16), (2.2, y, z + 1.17), (2.2, y, z + 1.185), .13, n=9)
    R.clutter(2.35, -5.1, 2.55, 1.6, 1.08, 26)
    R.clutter(2.8, 1.4, 5.5, 1.75, 1.08, 16)
    for i, y in enumerate((-4.6, -3.1, -1.6)):                    # stoves, pots, a hood over them
        R.box("stov", (0.25, 0.25, 0.26), 7.1, y, .45, (1.0, 1.35, .9))
        R.box("glow_f", (1.0, 0.45, 0.18), 6.585, y - .2, .35, (.03, .7, .2))
        for q in (-.3, .3):
            k.cyl("tin_p", tone(TIN, rng.choice([.7, .9])), (7.1, y + q, z + .9), .24, rng.uniform(.25, .5), 12)
            k.cyl("soup2", rng.choice([(0.58, 0.34, 0.18), (0.66, 0.56, 0.36)]), (7.1, y + q, z + 1.16), .2, .012, 10)
        R.bl(6.6, y - .7, 7.65, y + .7)
    R.lamps.append([6.2, -3.0, .6, .8, 1.0, .5, .22])
    R.box("tin_h1", tone(TIN, .72), 7.2, -3.1, 2.1, (.9, 4.6, .4))
    k.rod("tin_v", tone(TIN, .75), (7.3, -3.1, z + 2.2), (7.3, -3.1, z + 2.9), .22, n=10)
    R.shelf(7.42, .6, 1.5, 2.0, .4, "W")
    R.shelf(7.42, 2.6, 2.0, 2.0, .4, "W", .95)
    R.box("plank2", WOOD, 4.7, -2.6, .86, (.9, 2.6, .08))
    R.box("plank0", tone(WOOD, .7), 4.7, -2.6, .42, (.7, 2.3, .8))
    R.bl(4.2, -3.95, 5.2, -1.25)
    R.clutter(4.4, -3.7, 5.0, -1.4, .9, 22)
    for i in range(3):
        P.sacks(k, rng, 3.4 + i * .8, -5.1, 3, z, .3)
    R.bl(3.0, -5.6, 5.6, -4.75)
    P.drum(k, rng, 6.9, 3.95, z); P.crate(k, rng, 6.95, -5.35, z, .5)
    R.bl(6.6, 3.6, 7.3, 4.3)
    # the room: tables, a long bench under the window, a stage of junk in the corner
    for x, y, q in ((-5.9, -3.9, False), (-5.7, -1.2, True), (-1.0, -3.7, False), (-2.7, -.6, False), (-5.9, 1.7, False), (-.4, 1.6, True)):
        R.table(x, y, .46, q, rng.randint(2, 4))
    R.rug(-3.2, -3.1, 1.7, 3.0, (0.52, 0.24, 0.18)); R.rug(-2.7, -.6, 2.6, 2.1)
    R.box("plank1", WOOD, -7.35, -1.6, .42, (.45, 5.0, .08)); R.box("plank0", tone(WOOD, .7), -7.35, -1.6, .2, (.35, 4.8, .4))
    R.bl(-7.65, -4.2, -7.1, .9)
    for i in range(5):
        c = rng.choice(CLOTHS)
        k.blob("cl_c%d" % int(sum(c) * 90), c, (-7.35, -3.7 + i * 1.0, z + .56), (.42, .6, .22), i, .1, 8)
    P.sign(N, rng, -6.2, z + 2.15, 1.9, .5, True)
    P.posters(N, rng, .4, z + 1.8, 7, 1.0); P.posters(E, rng, 3.7, z + 2.35, 4, 1.0)
    P.cables(N, rng, z + 2.62, 3); P.pipe(N, rng, -7.2, z, z + 2.8); P.cables(E, rng, z + 2.68, 3)
    N.box("plank1", WOOD, -3.0, .16, z + 1.62, (4.0, .3, .05))
    for i in range(16):
        c = rng.choice([(0.30, 0.42, 0.30), (0.52, 0.32, 0.18), CLOTHS[1], CLOTHS[2], PALE])
        k.rod("bt%d" % int(sum(c) * 90), c, N.at(-4.9 + i * .25, .18, z + 1.65), N.at(-4.9 + i * .25, .18, z + 1.65 + rng.uniform(.18, .34)), .055, .03, 7)
    P.posters(N, rng, -.3, z + 1.4, 3, .3)
    P.plant(k, rng, -7.2, 2.2, z, .34); R.bl(-7.5, 1.9, -6.9, 2.5)
    for x, y in ((-5.8, -2.6), (-2.2, -2.2), (1.2, -.4), (4.4, -.6), (-5.0, 2.2), (.2, 2.9)):
        R.hang(x, y, rng.uniform(1.95, 2.25), 1.0, rng.choice([LAMP, (1.0, 0.56, 0.30), LAMP]), rng.choice([(0.52, 0.22, 0.16), (0.30, 0.34, 0.33)]))
    laundry_line = P.laundry(k, rng, (3.0, 2.6, z + 2.4), (6.9, 3.4, z + 2.4), .15, .4)     # dish cloths drying over the kitchen  # noqa: F841
    # booths by the street wall, posts that hold the ceiling up, jars, a stack nobody has carried down yet
    for x in (-.1,):
        R.low(x - 1.35, -5.6, x - 1.35, -4.5, .8, (0.36, 0.25, 0.19)); R.low(x + 1.35, -5.6, x + 1.35, -4.5, .8, (0.36, 0.25, 0.19))
    for y0 in (2.9,):
        for x in (-7.0, -5.3, -3.6):
            R.box("plank1", WOOD, x, y0 + .55, .42, (.5, 1.1, .1)); R.box("cl_bn", CLOTHS[0], x, y0 + .55, .5, (.44, 1.0, .08)); R.box("plank0", tone(WOOD, .8), x + (.2 if x < -6 else -.2), y0 + .55, .7, (.08, 1.1, .6)); R.bl(x - .25, y0, x + .25, y0 + 1.1)
        for x in (-6.15, -4.45):
            R.box("plank2", tone(WOOD, 1.1), x, y0 + .6, .74, (.75, 1.0, .06)); R.clutter(x - .3, y0 + .2, x + .3, y0 + 1.0, .78, 6); R.bl(x - .4, y0 + .1, x + .4, y0 + 1.1)
    for x, y in ((-3.9, 1.6), (.5, .2), (-3.9, -2.4)):
        k.box("post", (0.30, 0.22, 0.18), (x, y, z + 1.4), (.2, .2, 2.8)); k.box("post2", (0.24, 0.34, 0.33), (x, y, z + .5), (.23, .23, 1.0)); R.bl(x - .1, y - .1, x + .1, y + .1)
        for i in range(3):
            c = CLOTHS[(i + int(x)) % 7]
            R.box("po%d" % int(sum(c) * 90), c, x, y - .12, 1.3 + i * .4, (.18, .01, .28))
    for a, c in (((-3.9, -2.4, z + 2.5), (.5, .2, z + 2.5)), ((-3.9, 1.6, z + 2.5), (.5, .2, z + 2.45)), ((-3.9, 1.6, z + 2.5), (-7.6, .4, z + 2.6))):
        q = k.wire(a, c, .22, .015, "wire0")
        for i in range(1, 9):
            k.blob("glow_b%d" % (i % 2), ((1.0, .62, .30), (0.95, 0.40, 0.24))[i % 2], tuple(q[i] - P.Vector((0, 0, .1))), (.15, .15, .2), 1, .02, 6)
    for i in range(5):
        P.L.jar(P.At(k, 0, 0, z), rng, -2.7 + (i % 3) * .5, 4.0 - (i // 3) * .45, rng.uniform(.18, .28), rng.choice([(0.62, 0.36, 0.24), (0.40, 0.44, 0.42)]))
    R.bl(-3.0, 3.3, -1.4, 4.4)
    for i in range(6):
        P.crate(k, rng, -6.9 + (i % 2) * .6, -5.0 + 0 * i, z + (i // 2) * .46, .56, rgb=rng.choice([WOOD, (0.52, 0.26, 0.2), (0.26, 0.38, 0.40)]))
    R.bl(-7.65, -5.65, -5.95, -4.7)
    R.stain(26); R.litter(80)
    return R


def f_clinic(k, rng):
    R = Room(k, rng, FL["1"], "1")
    z = R.z
    tiles(R, -7.65, -5.65, 7.65, 5.65, (1.5, .3), [(0.46, 0.40, 0.33), (0.40, 0.35, 0.30), (0.50, 0.44, 0.35)], .03, hole=(1.4, Y0, 6.2))
    N, E = back_walls(k, rng, "1", (0.60, 0.60, 0.50), (0.30, 0.44, 0.42))
    flight(k, rng, "up2", z + 2.7)
    k.box("dark", DARK, (-2.2, Y1 - .05, z + .7), (4.6, .1, 1.4))
    flight(k, rng, "up1")
    k.box("mort", P.MORTAR, (3.8, D2 - T / 2, z - 1.6), (5.2, T, 3.2))
    rail(k, 1.4, 6.2, z, ends=(1.4,))
    R.low(-1.2, -5.65, -1.2, -.9); R.low(-1.2, .7, -1.2, 2.9); R.low(2.9, -5.65, 2.9, -2.6)
    # waiting: odd chairs, a queue, plants somebody waters
    for i in range(5):
        c = rng.choice([(0.24, 0.36, 0.36), (0.46, 0.24, 0.18), WOOD])
        y = -4.9 + i * .8
        R.box("ch%d" % int(sum(c) * 90), c, -7.2, y, .44, (.5, .52, .08)); R.box("ch%d" % int(sum(c) * 90), c, -7.42, y, .72, (.08, .52, .5)); R.box("fr", IRON, -7.2, y, .2, (.4, .4, .4))
    R.bl(-7.65, -5.3, -6.9, -1.3)
    for i in range(4):
        c = rng.choice([(0.24, 0.36, 0.36), (0.50, 0.42, 0.28)])
        R.box("ch%d" % int(sum(c) * 90), c, -5.4 + i * .8, -5.25, .44, (.52, .5, .08)); R.box("ch%d" % int(sum(c) * 90), c, -5.4 + i * .8, -5.47, .7, (.52, .06, .5)); R.box("fr", IRON, -5.4 + i * .8, -5.25, .2, (.4, .4, .4))
    R.bl(-5.7, -5.65, -2.7, -4.95)
    R.table(-4.3, -2.2, .5, True, 0); R.rug(-4.4, -2.2, 2.6, 2.2)
    R.counter(-4.6, 1.2, -1.9, 1.75, 1.05, (0.30, 0.42, 0.40)); R.clutter(-4.4, 1.3, -2.1, 1.65, 1.1, 12)
    R.box("glow_s", (0.46, 0.76, 0.74), -3.2, 1.6, 1.35, (.6, .04, .4))
    for x, y in ((-7.2, .2), (-7.15, .9), (-6.6, .45)):
        P.plant(k, rng, x, y, z, rng.uniform(.26, .4), .1)
    R.bl(-7.6, -.2, -6.3, 1.2)
    R.shelf(-6.4, 5.35, 2.0, 2.0, .42, "S", .9, [PALE, (0.62, 0.70, 0.66), TIN, CLOTHS[1], (0.7, 0.66, 0.56)])
    # treatment: two beds behind curtains, a chair under a lamp, a bench of tools that used to be for engines
    for i, x in enumerate((3.9, 6.2)):
        R.bed(x, -4.3, rng.choice([(0.44, 0.56, 0.52), (0.60, 0.58, 0.50)]))
        P.laundry(k, rng, (x - .95, -5.4, z + 1.9), (x - .95, -2.9, z + 1.9), .05, 1.0) if i else None
        k.rod("fr", IRON, (x + .62, -3.5, z), (x + .62, -3.5, z + 1.7), .025, n=5)
        k.blob("bag", (0.66, 0.34, 0.26), (x + .62, -3.6, z + 1.55), (.18, .12, .3), 1, .05, 8)
        R.box("tin_m", tone(TIN, .9), x + .62, -5.2, .5, (.42, .4, 1.0)); R.box("glow_g", (0.36, 0.78, 0.60), x + .41, -5.2, .8, (.02, .3, .24))
    R.box("tin_m", tone(TIN, .85), 1.0, -2.2, .42, (.7, .7, .8)); R.box("cl_ch", (0.32, 0.42, 0.40), 1.0, -2.4, .86, (.75, 1.7, .16)); R.box("cl_ch", (0.32, 0.42, 0.40), 1.0, -1.5, 1.1, (.7, .16, .6))
    R.bl(.6, -3.3, 1.4, -1.4)
    k.rod("tin_p", TIN, (1.7, -2.2, z), (1.7, -2.2, z + 1.9), .04, n=6); k.rod("tin_p", TIN, (1.7, -2.2, z + 1.9), (1.1, -2.3, z + 2.1), .035, n=6)
    k.rod("tin_p", TIN, (1.05, -2.3, z + 1.95), (1.05, -2.3, z + 2.08), .34, .2, 12); k.cyl("glow_o", (1.0, 0.95, 0.82), (1.05, -2.3, z + 1.92), .26, .03, 12)
    R.lamps.append([1.05, -2.5, 1.6, 1.1, 1.0, .93, .78])
    R.box("tin_m", tone(TIN, .8), -.3, -4.6, .43, (.9, 1.5, .86)); R.clutter(-.65, -5.2, .05, -4.0, .88, 16); R.bl(-.8, -5.4, .2, -3.8)
    R.shelf(7.42, -1.3, 2.2, 2.0, .42, "W", .95, [PALE, (0.62, 0.70, 0.66), TIN, CLOTHS[1], CLOTHS[0], (0.7, 0.66, 0.56)])
    R.counter(4.6, .5, 7.2, 1.15, .92, (0.44, 0.44, 0.42), (0.60, 0.62, 0.58)); R.clutter(4.8, .6, 7.0, 1.05, .96, 20)
    R.box("tin_m", tone(TIN, .92), 7.2, 2.6, .75, (.8, 1.0, 1.5)); R.box("glow_g", (0.36, 0.78, 0.60), 6.785, 2.6, 1.1, (.02, .5, .3)); R.bl(6.7, 2.0, 7.65, 3.1)
    R.box("tin_m", tone(TIN, .7), 1.2, 1.9, .5, (.9, .6, .06)); R.clutter(.9, 1.7, 1.5, 2.1, .54, 8); R.box("fr", IRON, 1.2, 1.9, .25, (.8, .5, .04)); R.bl(.75, 1.6, 1.65, 2.2)
    P.posters(N, rng, -7.0, z + 2.4, 3, .6); P.sign(N, rng, .7, z + 2.2, 1.2, .5, False, .18, (0.62, 0.62, 0.54)); P.posters(E, rng, 2.0, z + 2.0, 6, 1.6)
    for q in (-3.6, -5.0):
        P.window(E, rng, q, z + 1.75, 1.1, 1.1, "bars")
    P.cables(N, rng, z + 2.64, 4); P.cables(E, rng, z + 2.6, 4); P.pipe(N, rng, 7.1, z, z + 2.8); P.pipe(E, rng, .6, z + 1.2, z + 2.8)
    for x, y, c in ((-5.0, -2.8, LAMP), (-3.4, 2.3, LAMP), (4.9, -3.0, (.86, .92, .80)), (4.4, 2.4, (.86, .92, .80)), (.6, 1.2, (.86, .92, .80))):
        R.hang(x, y, 2.2, 1.0, c)
    for y in (-4.9, -4.3, -3.7, 1.9, 2.4):                             # files in boxes, cots leaning, a wheelchair, water
        P.crate(k, rng, -1.6, y, z, .52, rgb=(0.50, 0.44, 0.34)); P.crate(k, rng, -1.62, y, z + .42, .46, rgb=(0.44, 0.40, 0.34)) if y != 1.9 else None
    R.bl(-1.95, -5.3, -1.2, -3.3); R.bl(-1.95, 1.6, -1.2, 2.8)
    R.rug(-4.0, .2, 3.4, 1.0, CLOTHS[1]); R.rug(1.4, -2.3, 2.0, 2.8, (0.34, 0.44, 0.42)); R.rug(-.2, 3.6, 4.4, .9, CLOTHS[2])
    for x, y in ((3.35, -1.9), (5.2, -1.9), (2.3, 3.0)):
        k.rod("tin_p", TIN, (x, y, z), (x, y, z + 1.85), .025, n=5)
    k.rod("tin_p", TIN, (3.35, -1.9, z + 1.85), (7.4, -1.9, z + 1.85), .025, n=5)
    for x in (3.6, 4.2):
        c = (0.50, 0.60, 0.56)
        k.grid("cl_cu", c, lambda u, v, x=x: (x + .6 * u, -1.9 + .07 * math.sin(u * 14), z + 1.82 - 1.5 * v), 12, 3)
    R.bl(3.3, -2.0, 4.8, -1.8)
    for x, y in ((5.4, 2.5), (6.0, 2.6), (3.1, .9)):
        k.cyl("tin_g", rng.choice([(0.30, 0.42, 0.46), (0.52, 0.30, 0.22)]), (x, y, z), .15, 1.1, 10); k.cyl("tin_p", TIN, (x, y, z + 1.1), .06, .16, 8); R.bl(x - .15, y - .15, x + .15, y + .15)
    R.table(1.6, -4.9, .4, True, 1); R.stool(5.0, -2.9); R.stool(.2, -2.9)
    for i in range(2):
        R.box("cl_ct%d" % i, tone((0.44, 0.46, 0.40), 1 + i * .15), 3.2 + i * .1, 3.75, .8, (.1, .7, 1.6), .1)
    R.stain(20); R.litter(50)
    return R


def f_rooms(k, rng):
    R = Room(k, rng, FL["2"], "2")
    z = R.z
    tiles(R, -7.65, -5.65, 7.65, 5.65, (1.9, .24), [(0.48, 0.35, 0.25), (0.42, 0.30, 0.22), (0.52, 0.40, 0.29)], .02, hole=(-4.6, Y0, .2))
    N, E = back_walls(k, rng, "2", (0.64, 0.50, 0.36))
    flight(k, rng, "up2")
    k.box("mort", P.MORTAR, (-2.2, D2 - T / 2, z - 1.6), (5.2, T, 3.2))
    rail(k, -4.6, .2, z, ends=(-4.6,))
    w = (0.60, 0.46, 0.34)
    for x0, x1 in ((-7.65, -6.0), (-4.9, -.9), (.2, 4.2), (5.3, 7.65)):
        R.low(x0, 2.6, x1, 2.6, .85, w)
    R.low(-2.6, -5.65, -2.6, 2.6, .85, w); R.low(2.6, -5.65, 2.6, 2.6, .85, w)
    # room 1: a family's. room 2: the one to rent. room 3: somebody who mends radios
    R.bed(-7.0, 1.2, CLOTHS[0]); R.bed(-7.0, -1.3, CLOTHS[2]); R.bed(-3.3, -4.4, CLOTHS[1])
    R.table(-5.0, -3.4, .5, True, 3); R.rug(-5.0, -.4, 2.0, 2.6); R.shelf(-7.0, -5.3, 1.1, 1.5, .4, "S"); R.shelf(-3.25, 2.25, 1.0, 1.5, .4, "S")
    R.box("tin_m", tone(TIN, .7), -5.4, -5.2, .42, (.9, .6, .84)); k.cyl("tin_p", TIN, (-5.5, -5.2, z + .84), .2, .26, 10); R.box("glow_f", (1, .45, .18), -5.4, -5.51, .4, (.5, .03, .16)); R.bl(-5.9, -5.6, -4.9, -4.85)
    P.laundry(k, rng, (-6.4, 2.2, z + 2.1), (-3.0, -2.2, z + 2.1), .2)
    R.bed(1.9, -4.4, CLOTHS[1]); R.rug(0, -2.0, 2.4, 3.0, CLOTHS[0]); R.table(-1.7, -4.8, .42, True, 1); R.shelf(-1.6, 2.25, 1.4, 1.6, .4, "S", .5)
    R.box("plank2", WOOD, 2.2, 1.6, .5, (.6, 1.1, 1.0)); R.clutter(2.0, 1.2, 2.4, 2.0, 1.02, 6); R.bl(1.85, 1.0, 2.6, 2.2)
    k.rod("tin_b", TIN, (.6, .9, z), (.6, .9, z + .3), .14, .18, 10); k.cyl("wat", (0.30, 0.38, 0.42), (.6, .9, z + .24), .15, .01, 10); R.bl(.42, .72, .78, 1.08)      # the roof leaks
    k.cyl("stn1", (0.27, 0.20, 0.17), (.6, .9, z + .012), .5, .003, 14)
    R.bed(6.9, -4.4, CLOTHS[4]); R.shelf(7.42, -1.4, 2.6, 2.1, .42, "W", .97); R.shelf(7.42, 1.4, 1.8, 1.7, .42, "W", .97)
    R.counter(3.0, -3.2, 3.6, .8, .8, (0.40, 0.30, 0.22)); R.clutter(3.05, -3.1, 3.55, .7, .84, 34); R.stool(4.1, -1.2); R.box("glow_s", (0.46, 0.76, 0.74), 3.2, -1.9, 1.05, (.05, .5, .36))
    for i in range(4):
        P.crate(k, rng, 3.2 + i * .62, -5.25, z + (.45 if i == 1 else 0), .55)
    R.bl(2.8, -5.6, 5.6, -4.9); R.rug(5.4, -1.4, 1.8, 2.2)
    # the landing
    R.shelf(3.0, 5.38, 1.8, 1.9, .4, "S", .7); R.table(4.8, 5.0, .4, True, 1); P.sacks(k, rng, 6.9, 4.9, 4, z, .35); R.bl(6.4, 4.4, 7.65, 5.65)
    P.plant(k, rng, -5.5, 5.2, z, .32); R.bl(-5.8, 4.9, -5.2, 5.6); P.drum(k, rng, -7.2, 5.2, z); R.bl(-7.6, 4.85, -6.85, 5.6)
    P.posters(N, rng, -6.2, z + 1.9, 5, 1.0); P.posters(N, rng, 5.9, z + 2.0, 6, 1.6); P.cables(N, rng, z + 2.6, 3); P.cables(E, rng, z + 2.62, 4)
    P.window(E, rng, -4.4, z + 1.7, 1.1, 1.2, "half"); P.window(E, rng, 3.6, z + 1.8, 1.0, 1.0, "lit"); P.pipe(N, rng, 3.8, z, z + 2.8)
    for x, y in ((-5.2, -2.6), (-4.2, 1.0), (-.2, -2.9), (4.9, -2.6), (5.2, .8), (3.4, 3.7), (-5.6, 3.6)):
        R.hang(x, y, rng.uniform(1.95, 2.2), .95)
    R.stain(8); R.litter(26)
    return R


def f_cellar(k, rng):
    R = Room(k, rng, FL["c"], "c")
    z = R.z
    tiles(R, -7.65, -5.65, 7.65, 5.65, (.62, .5), [(0.37, 0.32, 0.29), (0.32, 0.28, 0.26), (0.41, 0.35, 0.31)], .07, (0.22, 0.17, 0.15))
    # the earth it was dug into
    for x0, y0, x1, y1, h in ((-9.4, -7.4, 9.4, -6, .85), (-9.4, -6, -8, 7.4, .85), (-8, 6, 9.4, 7.4, 2.85), (8, -6, 9.4, 6, 2.85)):
        k.box("erth", (0.25, 0.18, 0.15), ((x0 + x1) / 2, (y0 + y1) / 2, z + h / 2 - .02), (x1 - x0, y1 - y0, h))
        for i in range(int((x1 - x0 + y1 - y0) * 2.2)):
            k.blob("erth%d" % (i % 3), tone((0.27, 0.20, 0.16), (.75, 1, 1.35)[i % 3]), (rng.uniform(x0, x1), rng.uniform(y0, y1), z + h), (rng.uniform(.2, .6),) * 2 + (.2,), i, .4, 6)
    N, E = back_walls(k, rng, "c", (0.40, 0.33, 0.28)) if False else (Face(k, "S", -7.65, 5.65, 7.65, 6), Face(k, "W", 7.65, -5.65, 8, 5.65))
    for F in (N, E):                                                 # bare old brick, wet below
        nz = 19
        for i in range(nz):
            t = F.a - (.2 if i % 2 else 0)
            while t < F.e:
                key, c = k.pick(rng, "obr", tone((0.46, 0.31, 0.24), .72 + .5 * i / nz), (.72, .86, 1.0, 1.14))
                if rng.random() > .015:
                    F.box(key, c, t + .2, .0 + rng.uniform(-.01, .03), z + (i + .5) * .15, (.375, .14, .125))
                t += .4
        F.box("mort", tone(P.MORTAR, .7), (F.a + F.e) / 2, -.17, z + 1.42, (F.e - F.a + .7, .34, 2.85))
    stubs(k, z)
    flight(k, rng, "down")
    k.box("dark", DARK, (-2.6, Y1 - .05, z + .6), (3.4, .1, 1.2))
    rail(k, -4.4, -1.6, z)
    for x, y in ((-3.0, -1.6), (2.2, -1.6), (2.2, 2.4)):               # brick piers, cut low like the walls
        R.box("pier", (0.42, 0.29, 0.23), x, y, .45, (.8, .8, .9)); R.box("cut", (0.34, 0.27, 0.23), x, y, .91, (.82, .82, .03)); R.bl(x - .4, y - .4, x + .4, y + .4)
    # what nobody declared
    for x in (1.6, 3.9, 6.2):
        R.shelf(x, 5.38, 2.1, 2.2, .46, "S", .95)
    R.shelf(7.4, 3.4, 2.2, 2.2, .46, "W", .95); R.shelf(7.4, .8, 2.2, 2.2, .46, "W", .9)
    R.counter(3.6, -.4, 4.2, 3.2, 1.0, (0.33, 0.24, 0.19)); R.clutter(3.7, -.2, 4.1, 3.0, 1.06, 26); R.box("glow_s", (0.86, 0.58, 0.26), 3.9, 2.5, 1.3, (.06, .4, .36))
    for i in range(9):
        a, b = rng.uniform(3.6, 7.2), rng.uniform(-5.2, -3.8)
        P.crate(k, rng, a, b, z, rng.uniform(.6, .85), rgb=rng.choice([WOOD, (0.34, 0.38, 0.32), (0.44, 0.34, 0.24)]))
        if rng.random() < .5:
            P.crate(k, rng, a, b, z + .62, .55)
    R.bl(3.2, -5.65, 7.65, -3.4)
    L_ = P.L
    P_ = [(3.4, -5.3, z + 1.5), (7.2, -5.3, z + 1.55), (7.2, -3.7, z + 1.35), (3.4, -3.7, z + 1.3)]
    L_.cloth(k, "cl_tarp", (0.30, 0.33, 0.28), *P_, sag=.2, seed=3)
    for x, y, r, h in ((-6.6, -4.4, .62, 1.7), (-5.2, -4.6, .5, 1.4), (-6.8, -2.8, .45, 1.2)):      # the still
        k.cyl("cop", (0.58, 0.34, 0.22), (x, y, z + .25), r, h, 18); k.blob("cop", (0.62, 0.37, 0.24), (x, y, z + .25 + h), (r * 2, r * 2, .7), 1, .02, 14); k.cyl("fr", IRON, (x, y, z), r * .8, .26, 12)
        k.cyl("copr", (0.40, 0.23, 0.16), (x, y, z + .8), r * 1.03, .07, 18); R.bl(x - r, y - r, x + r, y + r)
    k.rod("cop", (0.62, 0.37, 0.24), (-6.6, -4.4, z + 2.2), (-5.2, -4.6, z + 1.95), .06, n=7); k.rod("cop", (0.62, 0.37, 0.24), (-6.6, -4.4, z + 2.2), (-6.8, -2.8, z + 1.75), .06, n=7)
    R.box("glow_f", (1.0, 0.45, 0.18), -6.0, -4.95, .18, (.5, .4, .1)); R.lamps.append([-5.9, -3.9, .5, .9, 1.0, .5, .22])
    for i in range(5):
        P.drum(k, rng, -4.2 + i * .62, -5.25, z)
    R.bl(-4.6, -5.65, -1.3, -4.9)
    R.table(-.4, .6, .62, False, 4); R.rug(-.4, .6, 2.8, 2.6, (0.36, 0.24, 0.24))
    R.bed(-6.9, .8, CLOTHS[6]); P.sacks(k, rng, -7.0, 2.7, 4, z, .3); R.bl(-7.5, 2.3, -6.5, 3.1)
    P.crate(k, rng, .2, 5.1, z, .7); P.crate(k, rng, .25, 5.1, z + .55, .5); R.bl(-.3, 4.7, .5, 5.65)
    # the tunnel somebody boarded up
    E.box("dark", (0.07, 0.06, 0.07), -2.0, .1, z + 1.05, (1.7, .12, 2.1))
    for i in range(6):
        key, c = k.pick(rng, "plank", WOOD, (.7, .9, 1.1))
        E.box(key, c, -2.0, .2, z + .3 + i * .33, (2.0, .06, .2), 0, rng.uniform(-.16, .16))
    P.sign(E, rng, -2.0, z + 2.4, 1.1, .32, False, .16, (0.52, 0.22, 0.16))
    P.pipe(N, rng, -6.6, z, z + 2.8, .12, RUST); P.cables(N, rng, z + 2.5, 3); P.cables(E, rng, z + 2.45, 3); P.posters(N, rng, -6.9, z + 1.6, 3, .5)
    k.rod("pipe_b", RUST, (-7.6, 5.35, z + 2.2), (7.6, 5.35, z + 2.2), .11, n=9); k.rod("pipe_b2", (0.32, 0.36, 0.36), (-7.6, 5.4, z + 2.45), (7.6, 5.4, z + 2.45), .07, n=8)
    for x, y, s in ((-1.6, -2.8, .9), (-5.0, 1.6, .6), (.9, -4.2, .7)):       # it never quite dries
        for j in range(4):
            k.cyl("pud", (0.20, 0.23, 0.25), (x + rng.uniform(-.4, .4), y + rng.uniform(-.3, .3), z + .013 + j * .0002), s * rng.uniform(.4, .8), .002, 14)
    for x, y in ((-5.6, -1.4), (-.4, .4), (5.6, 1.6), (5.2, -2.6), (-.6, -3.6), (-6.4, 3.6)):
        R.hang(x, y, rng.uniform(1.9, 2.1), 1.05, rng.choice([LAMP, (1.0, 0.60, 0.32)]))
    R.stain(12, c=(0.17, 0.14, 0.13)); R.litter(30)
    return R


FLOORS = {"c": f_cellar, "0": f_bar, "1": f_clinic, "2": f_rooms}
SEEDS = {"c": 301, "0": 302, "1": 303, "2": 304}


def outside(k):
    P.building(k, random.Random(HOUSE["seed"]), HOUSE)


def cut(b, k, lv, clip, wear):
    """the house opened at one storey: what is under it as the street sees it, its own walls cut low towards the camera"""
    wear(True)
    room = FLOORS[lv](k, random.Random(SEEDS[lv]))
    if lv != "c":
        k.done()
        wear(False)
        i = ORDER.index(lv) - 1
        rng = random.Random(HOUSE["seed"])
        for j in range(i):
            P.storey(k, rng, HOUSE, j, only=True)
            z0, z1 = HOUSE["z"][j], HOUSE["z"][j + 1]
            hole = {("1", 0): (1.4, 6.2), ("2", 1): (-4.6, .2)}.get((lv, j))
            for x0, y0, x1, y1 in ([(-W2, -D2, W2, D2)] if not hole else [(-W2, -D2, W2, Y0), (-W2, Y0, hole[0], D2), (hole[1], Y0, W2, D2)]):
                k.box("mort", P.MORTAR, ((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2 - .12), (x1 - x0 - .08, y1 - y0 - .08, z1 - z0 - .22))
        k.done()
        wear(False)
        o = P.Kit(b)
        P.storey(o, rng, HOUSE, i, only=True)
        clip(o, FL[lv] + .85)
        stubs(k, FL[lv], .85, DOOR if lv == "0" else None)
        if lv == "0":
            k.box("stp", tone(PALE, .55), (DOOR[0], -D2 + T / 2, .1), (DOOR[1], T, .18))
    k.done()
    return room


# ------------------------------------------------------------------ where he can walk
RES, X0, Z0, NX, NZ, GM, G0 = .1, -9.0, -7.0, 180, 146, .05, -3.2


def walk_map(rooms):
    """rooms {lv: Room} -> {lv: picture (red 1 = floor, 2.. = stairs, green = height)}, problems"""
    import numpy as np
    yy, xx = np.mgrid[0:NZ, 0:NX]
    x, y = X0 + (xx + .5) * RES, -(Z0 + (yy + .5) * RES)
    ids = {n: i + 2 for i, n in enumerate(STAIRS)}
    out = {}
    for lv in ORDER:
        a, c = W2 - T - .22, D2 - T - .22
        r = ((abs(x) < a) & (abs(y) < c)).astype(np.uint8)
        g = np.full(x.shape, FL[lv])
        if lv == "0":
            m = (abs(x - DOOR[0]) < DOOR[1] / 2 - .12) & (y > -7.55) & (y < -5.2)
            r[m] = 1
            g[m] = np.clip((y[m] + 7.0) / 1.0, 0, 1) * FL["0"]
        for x0, y0, x1, y1 in rooms[lv].blocks:
            r[(x > x0 - .19) & (x < x1 + .19) & (y > y0 - .19) & (y < y1 + .19)] = 0
        for n, (lo, hi, sx0, sx1) in STAIRS.items():
            if lv not in (lo, hi):
                continue
            r[(x > sx0 - .1) & (x < sx1 + .1) & (y > Y0 - .16)] = 0       # the hole or the space under it, and its rail
            m = (x > sx0 - .12) & (x < sx1 + .12) & (y > Y0 + .16) & (y < Y1 - .1)
            r[m] = ids[n]
            k = np.clip((x - sx0) / (sx1 - sx0), 0, 1)
            g[m] = (FL[lo] + (FL[hi] - FL[lo]) * (k if UPHILL[n] > 0 else 1 - k))[m]
            up_east = UPHILL[n] > 0
            shut_e = (lv == lo) == up_east                                # the far end is closed on this storey
            e = (x > sx1 + .02) & (x < sx1 + .3) if shut_e else (x < sx0 - .02) & (x > sx0 - .3)
            r[e & (y > Y0 - .16)] = 0
        im = np.zeros((NZ, NX, 3), np.uint8)
        im[..., 0] = r
        im[..., 1] = np.clip(np.round((g - G0) / GM), 0, 255)
        out[lv] = im
    return out, ids


def reach(maps, ids, spots):
    """flood from the street door over all storeys; spots [(lv, x, y, name)] must be reached"""
    import numpy as np
    from collections import deque
    cell = lambda px, py: (int((-py - Z0) / RES), int((px - X0) / RES))  # noqa: E731
    seen = {k: np.zeros(m.shape[:2], bool) for k, m in maps.items()}
    q = deque([("0", *cell(DOOR[0], -7.0))])
    seen["0"][q[0][1:]] = True
    pair = {ids[n]: (v[0], v[1], (FL[v[0]] + FL[v[1]]) / 2) for n, v in STAIRS.items()}
    while q:
        k, i, j = q.popleft()
        r, g = maps[k][i, j, 0], maps[k][i, j, 1] * GM + G0
        nb = [(k, i + 1, j), (k, i - 1, j), (k, i, j + 1), (k, i, j - 1)]
        if r in pair and abs(g - pair[r][2]) < .2:
            nb.append((pair[r][1] if k == pair[r][0] else pair[r][0], i, j))
        for n in nb:
            if 0 <= n[1] < NZ and 0 <= n[2] < NX and maps[n[0]][n[1], n[2], 0] and not seen[n[0]][n[1:]] and abs(maps[n[0]][n[1], n[2], 1] * GM + G0 - g) < .3:
                seen[n[0]][n[1:]] = True
                q.append(n)
    bad = 0
    for lv, m in maps.items():
        f = m[..., 0] == 1
        print("floor", lv, "%.0f m2, reached %.0f%%" % (f.sum() * RES * RES, 100 * seen[lv][f].mean()))
        bad += seen[lv][f].mean() < .93
        m[~seen[lv]] = 0
    for lv, x, y, name in spots:
        i, j = cell(x, y)
        if not seen[lv][max(0, i - 4):i + 5, max(0, j - 4):j + 5].any():
            bad += 1
            print("NOT REACHED", lv, name)
    print("walk problems", bad)
    return bad
