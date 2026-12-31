"""Back alleys (Grigor 12-31: "I want the alley to look like an alley, like a path between the buildings. So there should be added
to the library back alleys, types of stuff"). Three sets, for any city:

  lane_*   the path itself: worn setts falling to a wet gutter in the middle, laid length after length (n = runs north, e = runs east)
  al_*     what stands in it. _w leans on a wall to the east of it, _s on a wall to the north: the two walls this view shows
  cut_*    a house that gave way (SeePast): its floors and what is left of its walls, so the gap beside it still reads as a gap

pixel/library/alley_kit.gd lays them out. Metres, x east, y north, z up.
"""
import math
import random

import city_parts as P

LEN, WIDE = 4.0, 3.3
OUT = .45                                              # a leaning thing's ground point is this far out from its wall
SETT = (0.47, 0.42, 0.38)
MOSS = (0.33, 0.36, 0.20)


# ------------------------------------------------------------------ the path
def lane(k, seed, east):
    r = random.Random(seed)
    N, V = P.noise.noise, P.Vector

    def put(key, c, u, v, z, su, sv, h, rot=0.0):       # u along the lane, v across it
        if east:
            k.box(key, c, (u, v, z), (su, sv, h), (0, 0, rot))
        else:
            k.box(key, c, (-v, u, z), (sv, su, h), (0, 0, rot))

    def disc(key, c, u, v, z, s):
        k.cyl(key, c, (u, v, z) if east else (-v, u, z), s, .003, 14)

    def bed(a, b):
        u, v = -LEN / 2 - .1 + (LEN + .2) * a, (b - .5) * (WIDE + .1 + .22 * N(V((a * 5, b * 3, seed))))
        z = .008 + .03 * abs(v) / WIDE
        return (u, v, z) if east else (-v, u, z)
    k.grid("dirt", (0.40, 0.31, 0.25), bed, 20, 12)
    rows = int(LEN / .205)
    for i in range(rows):                               # setts across the lane, every row starting somewhere else
        u = -LEN / 2 + (i + .5) * LEN / rows
        v = -WIDE / 2 + r.uniform(0, .2)
        while v < WIDE / 2 - .1:
            w = r.uniform(.2, .34)
            c = v + w / 2
            far = abs(c) / (WIDE / 2)
            if abs(c) > .17 and r.random() > .04 + .75 * max(0, far - .82) / .18 + (.7 if N(V((u * .8, c * .8, seed * 3))) > .42 else 0):
                key, q = k.pick(r, "sett", SETT, (.7, .82, .93, 1.02, 1.12))
                put(key, q, u + r.uniform(-.012, .012), c, .03 + .05 * far + r.uniform(-.007, .007), LEN / rows - .03, w - .03, .06, r.uniform(-.05, .05))
            v += w
    for q in (-1, 1):                                   # the gutter: two lines of long stones and black water between them
        u = -LEN / 2
        while u < LEN / 2 - .05:
            w = min(r.uniform(.5, .9), LEN / 2 - u)
            key, c = k.pick(r, "gst", (0.42, 0.38, 0.35), (.8, .92, 1.05))
            put(key, c, u + w / 2, q * .2, .035, w - .03, .13, .06)
            u += w
    put("gutw", (0.16, 0.18, 0.19), 0, 0, .036, LEN, .27, .01)
    for i in range(16):
        disc("wet%d" % (i % 2), ((0.30, 0.36, 0.38), (0.22, 0.25, 0.26))[i % 2], r.uniform(-1.7, 1.7), r.uniform(-.07, .07), .0425 + i * .0001, r.uniform(.06, .15))
    if seed % 2:                                        # a grate, and the puddle that stands by it because it is blocked
        put("iron_c", (0.25, 0.24, 0.24), .6, 0, .062, .62, .5, .03)
        for i in range(6):
            put("dark", P.DARK, .36 + i * .096, 0, .08, .04, .38, .01)
        for i in range(8):
            a, q = r.uniform(0, 6.28), r.uniform(0, .5)
            disc("pud", (0.30, 0.36, 0.39), -.5 + math.cos(a) * q * 1.2, .25 + math.sin(a) * q * .7, .083 + i * .0002, r.uniform(.16, .34))
    else:                                               # a trench somebody filled in with what he had
        for i in range(5):
            put("asp%d" % (i % 3), P.tone((0.29, 0.27, 0.27), r.uniform(.85, 1.2)), -.9 + r.uniform(-.05, .05), -1.3 + i * .62, .085, .55, .65, .02, r.uniform(-.06, .06))
    for i in range(46):                                 # moss and black damp along the feet of the walls
        q = r.choice([-1, 1])
        c = r.choice([MOSS, MOSS, (0.24, 0.27, 0.17), (0.22, 0.19, 0.17)])
        p = (r.uniform(-1.95, 1.95), q * r.uniform(1.12, 1.6))
        k.blob("moss%d" % int(sum(c) * 90), c, (*(p if east else (-p[1], p[0])), .07), (r.uniform(.1, .34), r.uniform(.1, .3), .06), i, .4, 7)
    for i in range(34):
        c = r.choice([P.PALE, P.PALE, P.TIN, P.RUST, (0.26, 0.22, 0.20), P.CLOTHS[0], P.CLOTHS[1]])
        put("lit%d" % int(sum(c) * 90), c, r.uniform(-1.95, 1.95), r.choice([-1, 1]) * r.triangular(.1, 1.6, 1.4), .11, r.uniform(.06, .24), r.uniform(.05, .16), .03, r.uniform(0, 3))
    for i in range(12):                                 # weeds in the joints
        q, u = r.choice([-1, 1]) * r.uniform(1.2, 1.6), r.uniform(-1.9, 1.9)
        x, y = (u, q) if east else (-q, u)
        g = r.choice([(0.42, 0.42, 0.22), (0.32, 0.38, 0.20)])
        for j in range(5):
            k.rod("wd%d" % int(sum(g) * 90), g, (x, y, .04), (x + r.uniform(-.16, .16), y + r.uniform(-.16, .16), r.uniform(.14, .34)), .022, .008, 4)


# ------------------------------------------------------------------ a house that gave way
CUT = 3.6


def floor(k, seed, kind, full=False):
    """a room's floor in the dark of a house nobody opened to him: seen from above, dim, so the lane beside it is what the eye finds"""
    r = random.Random(seed)
    s = CUT / 2
    k.box("dark", (0.15, 0.13, 0.13), (0, 0, .02), (CUT, CUT, .04))
    if kind == "tile":
        n = 9
        for i in range(n):
            for j in range(n):
                if r.random() > .1:
                    key, c = k.pick(r, "ti%d" % ((i + j) % 2), ((0.32, 0.27, 0.25), (0.22, 0.25, 0.25))[(i + j) % 2], (.86, 1, 1.1))
                    k.box(key, c, (-s + (i + .5) * CUT / n, -s + (j + .5) * CUT / n, .045), (CUT / n - .025, CUT / n - .025, .03))
    elif kind == "wood":
        y = -s
        while y < s - .02:
            x = -s
            while x < s - .02:
                w = min(r.uniform(.9, 2.2), s - x)
                if r.random() > .05:
                    key, c = k.pick(r, "bd", (0.30, 0.23, 0.18), (.78, .92, 1.05, 1.18))
                    k.box(key, c, (x + w / 2, y + .1, .045), (w - .02, .18, .03))
                x += w
            y += .2
    for i in range(4):
        q = r.uniform(.2, .6)
        k.cyl("soil", (0.16, 0.13, 0.12), (r.uniform(-s + q, s - q), r.uniform(-s + q, s - q), .0605 + i * .0003), q, .002, 12)
    if not full:
        return
    if kind == "tile":                                  # shelves and a counter, seen from above
        k.box("shf", (0.24, 0.18, 0.14), (-.5, 1.1, .28), (1.9, .42, .5))
        for i in range(8):
            c = P.tone(r.choice(P.CLOTHS + [P.TIN]), .5)
            k.box("gd%d" % int(sum(c) * 90), c, (-1.3 + i * .22, 1.1, .56), (.17, r.uniform(.2, .34), .06))
        k.box("tb", (0.30, 0.23, 0.17), (.8, -.8, .3), (.8, .8, .05))
    else:                                               # a rug, a chest, a bed's end
        c = P.tone(P.CLOTHS[r.randrange(7)], .55)
        k.box("rug", c, (.2, -.3, .066), (1.7, 1.1, .012), (0, 0, .06)); k.box("rug2", P.tone(c, 1.4), (.2, -.3, .074), (1.4, .8, .006), (0, 0, .06)); k.box("rug", c, (.2, -.3, .079), (1.15, .56, .006), (0, 0, .06))
        k.box("shf", (0.24, 0.18, 0.14), (-1.2, 1.1, .25), (.9, .5, .44))


def stub(k, seed, east, ln=3.2, h=.5, t=.34):
    """a length of wall cut off at the knee: brick through and through, plaster on both faces"""
    r = random.Random(seed)

    def put(key, c, u, v, z, su, sv, hh, rot=0.0):
        k.box(key, c, (u, v, z) if east else (v, u, z), (su, sv, hh) if east else (sv, su, hh), (0, 0, rot))
    put("mort", P.tone(P.MORTAR, .9), 0, 0, h / 2 - .03, ln, t - .06, h - .06)
    for q in (-1, 1):
        u = -ln / 2
        while u < ln / 2 - .02:
            w = min(r.uniform(.3, .9), ln / 2 - u)
            key, c = k.pick(r, "plst", (0.60, 0.50, 0.39), (.8, .92, 1.02))
            put(key, c, u + w / 2, q * (t / 2 - .02), h / 2 - .02, w, .05, h - r.uniform(.02, .12))
            u += w
    for row in (-1, 1):                                 # the top, two bricks wide
        u = -ln / 2 - (.1 if row > 0 else 0)
        while u < ln / 2 - .03:
            a, b = max(u, -ln / 2), min(u + .235, ln / 2)
            if r.random() > .07:
                key, c = k.pick(r, "brk", (0.66, 0.44, 0.32), (.78, .9, 1.0, 1.12))
                put(key, c, (a + b) / 2, row * .073, h - .03 + r.uniform(-.02, .02), b - a - .02, .125, .08, r.uniform(-.03, .03))
            u += .235


# ------------------------------------------------------------------ what stands in it
class Lean(P.Face):
    """t along the wall, out from it: the wall is OUT behind the thing's ground point"""
    def __init__(self, k, face, w):
        super().__init__(k, face, *((-w / 2, OUT, w / 2, 9) if face == "S" else (OUT, -w / 2, 9, w / 2)))

    def blob(self, key, rgb, t, out, z, s, seed=1, rough=.05, n=10):
        self.k.blob(key, rgb, self.at(t, out, z), s if self.f == "S" else (s[1], s[0], s[2]), seed, rough, n)

    def cyl(self, key, rgb, t, out, z, r, h, n=14):
        self.k.cyl(key, rgb, self.at(t, out, z), r, h, n)


def bins(F, r):
    """two of the city's own bins, neither of them shut, and what no longer went in"""
    for t, c in ((-.62, (0.22, 0.33, 0.31)), (.42, (0.36, 0.31, 0.24))):
        F.box("bn%d" % int(c[0] * 99), c, t, .42, .62, (.86, .62, .92))
        for q in (-.3, 0, .3):
            F.box("bnr%d" % int(c[0] * 99), P.tone(c, .74), t + q, .745, .6, (.07, .04, .84))
        F.box("fr", P.IRON, t, .42, 1.09, (.92, .68, .05)); F.box("bnd", P.DARK, t, .42, 1.1, (.78, .54, .05))
        F.box("bl%d" % int(c[0] * 99), P.tone(c, 1.2), t, .1, 1.36, (.92, .06, .58), .3)
        for q in (-.33, .33):
            F.cyl("tyre", (0.14, 0.13, 0.14), t + q, .66, .01, .08, .14, 8)
        for i in range(3):
            q = r.choice([(0.17, 0.17, 0.19), (0.23, 0.25, 0.27), (0.50, 0.42, 0.30)])
            F.blob("sk%d" % int(sum(q) * 90), q, t + r.uniform(-.2, .2), .4 + r.uniform(-.1, .1), 1.2 + i * .06, (.45, .42, .36), i, .35, 9)
    P.sacks(F.k, r, *F.at(1.25, .5, 0)[:2], 4, 0, .22)
    P.posters(F, r, -.1, .72, 0)
    F.box("cbd", (0.55, 0.42, 0.28), -1.3, .25, .42, (.5, .06, .84), -.22, .1); F.box("cbd2", (0.48, 0.36, 0.24), -1.22, .36, .33, (.62, .05, .66), -.3, -.15)
    for i in range(14):
        c = r.choice([P.PALE, P.TIN, P.RUST, P.CLOTHS[0], P.CLOTHS[1]])
        F.box("lit%d" % int(sum(c) * 90), c, r.uniform(-1.5, 1.6), r.uniform(.8, 1.25), .1, (r.uniform(.07, .24), r.uniform(.05, .18), .04), 0, 0)


def crates(F, r):
    """a kitchen's back step: crates to sit on, a pot of ash, and the cat that owns it all"""
    cols = [(0.30, 0.40, 0.42), (0.62, 0.30, 0.20), P.WOOD, (0.62, 0.48, 0.24)]
    for i, (t, o, z) in enumerate(((-.9, .3, 0), (-.9, .32, .42), (-.86, .3, .84), (-.25, .3, 0), (-.28, .28, .42), (.95, .75, 0), (.35, .9, 0))):
        P.crate(F.k, r, *F.at(t, o, z)[:2], z, .54, .4, r.uniform(-.12, .12), cols[(i * 3 + 1) % 4])
    F.box("cl_x", P.CLOTHS[2], -.28, .28, .86, (.5, .5, .07))
    c = (0.60, 0.38, 0.20)                              # the cat, asleep
    F.blob("cat", c, -.28, .3, .99, (.42, .3, .2), 1, .04, 12); F.blob("cat", c, -.08, .4, 1.0, (.18, .17, .16), 2, .02, 10)
    for q in (-.05, .05):
        F.k.rod("cat2", P.tone(c, .7), F.at(-.07 + q, .4, 1.06), F.at(-.07 + q * 1.3, .4, 1.14), .035, .005, 5)
    F.k.rod("cat2", P.tone(c, .75), F.at(-.46, .38, .95), F.at(-.2, .52, .93), .035, .03, 6)
    for i in range(7):                                  # bottles nobody took back
        c = [(0.26, 0.38, 0.26), (0.40, 0.26, 0.14), (0.44, 0.50, 0.48)][i % 3]
        t, o = .25 + (i % 4) * .15, .22 + (i // 4) * .16
        F.k.rod("btl%d" % (i % 3), c, F.at(t, o, .02), F.at(t, o, .26), .05, .05, 7); F.k.rod("btl%d" % (i % 3), c, F.at(t, o, .26), F.at(t, o, .36), .045, .018, 7)
    F.cyl("pot2", (0.34, 0.33, 0.33), .95, .3, 0, .22, .3, 12); F.cyl("ash", (0.58, 0.55, 0.50), .95, .3, .29, .19, .02, 12)


def grow(F, r):
    """somebody grows beans and herbs in tins, and the beans have found the wires"""
    for i, t in enumerate((-1.0, -.45, .15, .7, 1.1)):
        P.plant(F.k, r, *F.at(t, .28 + .12 * (i % 2), .0), .24 + .05 * (i % 3), .1)
    F.box("plank0", P.WOOD, -.1, .85, .22, (1.7, .3, .05))
    for q in (-.85, .65):
        F.box("plank0", P.tone(P.WOOD, .8), q, .85, .1, (.1, .28, .2))
    for i in range(6):
        P.plant(F.k, r, *F.at(-.8 + i * .29, .85, .25), .11, .1)
    for i in range(5):
        F.k.rod("wire0", (0.12, 0.11, 0.12), F.at(-1.0 + i * .5, .1, .2), F.at(-1.1 + i * .5, .08, 2.9), .012, .012, 4)
    F.k.rod("fr", P.IRON, F.at(-1.25, .1, 2.9), F.at(1.15, .1, 2.9), .025, .025, 5)
    for i in range(110):
        z = 2.85 * r.random() ** 1.25 + .35
        t = r.uniform(-1.1, 1.1) * (1 - .25 * z / 3)
        g = r.choice([(0.27, 0.38, 0.19), (0.22, 0.32, 0.19), (0.37, 0.43, 0.22)])
        F.blob("lf%d" % int(sum(g) * 90), g, t, .14 + r.uniform(0, .14), z, (r.uniform(.14, .28), .1, r.uniform(.12, .24)), i, .4, 6)
    for i in range(7):
        F.blob("bl_r", (0.70, 0.28, 0.20), r.uniform(-.9, .9), .3, r.uniform(.8, 2.4), (.08, .08, .08), i, .1, 6)


def nook(F, r):
    """where somebody sleeps: a tarp off the wall, a mattress, a kettle on a tin of coals"""
    F.box("mat", (0.42, 0.36, 0.33), -.25, .5, .1, (1.8, .8, .16)); F.blob("bl1", P.CLOTHS[1], .1, .5, .25, (1.2, .78, .26), 3, .18, 12); F.blob("pil", (0.66, 0.60, 0.50), -.95, .45, .26, (.4, .5, .18), 2, .1, 10)
    P.L.cloth(F.k, "cl_tp", (0.24, 0.36, 0.40), F.at(-1.35, 1.12, 1.25), F.at(1.15, 1.16, 1.32), F.at(1.15, .06, 1.98), F.at(-1.35, .06, 1.92), sag=.1, seed=4)
    F.box("cl_p1", P.CLOTHS[2], -.55, .62, 1.67, (.5, .42, .02), -.55)
    for t, h in ((-1.3, 1.27), (1.1, 1.34)):
        F.k.rod("pole", P.WOOD, F.at(t, 1.1, 0), F.at(t, 1.1, h), .035, .03, 6)
    F.cyl("tin_k", P.RUST, 1.35, .75, 0, .17, .26, 12); F.cyl("glow_c", (1.0, .45, .18), 1.35, .75, .265, .13, .01, 10); F.blob("ket", (0.30, 0.30, 0.31), 1.35, .75, .4, (.26, .26, .22), 1, .02, 10)
    F.k.rod("ket", (0.30, 0.30, 0.31), F.at(1.45, .8, .4), F.at(1.57, .86, .5), .03, .02, 5)
    F.k.rod("wire0", (0.12, 0.11, 0.12), F.at(-1.2, .2, 1.85), F.at(-1.2, .2, 1.5), .01, .01, 4); F.blob("glow_ln", (0.95, 0.62, 0.32), -1.2, .2, 1.4, (.15, .15, .2), 1, .02, 8)
    P.crate(F.k, r, *F.at(-1.5, .75, 0)[:2], 0, .45, .4); F.box("bk", P.CLOTHS[0], -1.5, .75, .43, (.22, .3, .06)); P.posters(F, r, .4, 1.5, 3, .8)


def units(F, r):
    """the coolers of the kitchens above, on a frame out of old rail, and the pipes that go up with them"""
    for q in (-1.05, 1.05):
        for o in (.12, .72):
            F.k.rod("fr", P.IRON, F.at(q, o, 0), F.at(q, o, 1.75), .04, .04, 5)
    for z in (.28, 1.08):
        F.box("fr", P.IRON, 0, .42, z, (2.2, .7, .06))
        for i, t in enumerate((-.53, .53)):
            c = P.tone(P.TIN, r.choice([.8, .92, 1.05]))
            F.box("cool%d" % int(c[0] * 99), c, t, .42, z + .37, (.94, .5, .66)); F.k.rod("vent", P.DARK, F.at(t - .12, .66, z + .37), F.at(t - .12, .685, z + .37), .25, .25, 16)
            for j in range(4):
                a = j * math.pi / 4 + i
                F.k.rod("ribs", P.tone(P.TIN, .75), F.at(t - .12 - math.cos(a) * .25, .7, z + .37 - math.sin(a) * .25), F.at(t - .12 + math.cos(a) * .25, .7, z + .37 + math.sin(a) * .25), .014, .014, 4)
            P.soot(F, t, z + .05, .7, .25)
    for i, t in enumerate((-.9, -.62, .35, .8)):
        c = [P.RUST, P.TIN, (0.34, 0.37, 0.37), P.RUST][i]
        F.k.rod("pipe%d" % i, c, F.at(t, .14, 1.5), F.at(t, .14, 3.4), .05 + .02 * (i % 2), .05 + .02 * (i % 2), 8)
        for z in (2.1, 2.9):
            F.box("fr", P.IRON, t, .1, z, (.2, .16, .05))
    F.k.rod("duct", P.tone(P.TIN, .8), F.at(1.35, .3, .1), F.at(1.35, .3, 2.3), .19, .19, 12); F.k.rod("duct", P.tone(P.TIN, .8), F.at(1.35, .3, 2.3), F.at(1.35, .62, 2.55), .19, .2, 12); F.k.rod("dark", P.DARK, F.at(1.35, .62, 2.55), F.at(1.35, .64, 2.565), .16, .16, 12)
    for z in (.7, 1.4, 2.1):
        F.cyl("ductr", P.tone(P.TIN, .6), 1.35, .3, z, .205, .05, 12)
    for i in range(8):
        F.cyl("pud", (0.27, 0.32, 0.34), r.uniform(-.9, .9), r.uniform(.6, 1.0), .085 + i * .0002, r.uniform(.12, .26), .003, 12)
    P.cables(F, r, 1.95, 3, -1.2, 1.2)


def gas(F, r):
    """gas bottles in a cage, chained; two that would not fit; a mop, a broom, a bucket"""
    for i in range(5):
        c = [(0.50, 0.24, 0.17), (0.26, 0.37, 0.42), (0.60, 0.46, 0.22)][(i * 2) % 3]
        t, o = -1.0 + i * .36, .32 + .02 * (i % 2)
        if i == 4:
            t, o = 1.0, .6
        F.cyl("gb%d" % int(c[0] * 99), c, t, o, .02, .155, .95, 14); F.blob("gb%d" % int(c[0] * 99), c, t, o, .97, (.31, .31, .24), 1, .01, 12)
        F.cyl("fr", P.IRON, t, o, 1.05, .05, .14, 8); F.cyl("gbr", P.tone(c, .6), t, o, .5, .16, .06, 14)
    for q in (-1.22, .34):
        F.k.rod("fr", P.IRON, F.at(q, .58, 0), F.at(q, .58, 1.4), .03, .03, 5)
    for z in (.12, .75, 1.38):
        F.k.rod("fr", P.IRON, F.at(-1.22, .58, z), F.at(.34, .58, z), .025, .025, 5)
    for i in range(8):
        F.k.rod("rail", P.IRON, F.at(-1.1 + i * .19, .58, .1), F.at(-1.1 + i * .19, .58, 1.38), .012, .012, 4)
    P.tin(F, r, -.44, 1.52, 1.75, .8, .34)
    F.k.rod("plank0", P.WOOD, F.at(.62, .55, 0), F.at(.68, .1, 1.6), .02, .02, 5); F.box("mop", (0.62, 0.57, 0.48), .62, .55, .1, (.3, .16, .2)); F.cyl("bk2", (0.30, 0.42, 0.48), .7, .78, 0, .16, .28, 12)
    P.posters(F, r, .75, 1.7, 3, .5)


LEANS = {"bins": (bins, 3.0, 1.0, 1.7), "crates": (crates, 2.6, 1.1, 1.3), "grow": (grow, 2.5, 1.0, 3.0), "nook": (nook, 3.2, 1.15, 2.0), "units": (units, 2.9, .85, 3.4), "gas": (gas, 2.6, .85, 1.9)}


def lean(name, face, seed):
    fn, w, d, h = LEANS[name]

    def go(k, r):
        fn(Lean(k, face, w), r)
    return go, ((w, d) if face == "S" else (d, w)), h, seed


def arch(east, wide=3.3):
    """the way in: a brick arch between two houses, a lantern under it, a board with the lane's name"""
    def go(k, r):
        def put(key, c, u, v, z, su, sv, h, tilt=0.0):   # u across the lane, v along it
            if east:
                k.box(key, c, (v, u, z), (sv, su, h), (tilt, 0, 0))
            else:
                k.box(key, c, (u, v, z), (su, sv, h), (0, -tilt, 0))

        def at(u, v, z):
            return (v, u, z) if east else (u, v, z)
        a, t = wide / 2, .46
        for q in (-1, 1):                                # the piers
            put("mort", P.MORTAR, q * (a - .16), 0, 1.25, .32, t - .04, 2.5)
            for i in range(15):
                for f in (-1, 1):
                    key, c = k.pick(r, "brk", P.BRICK, (.66, .8, .94, 1.06, 1.18))
                    put(key, c, q * (a - .16) + (.03 if i % 2 else -.03), f * (t / 2 - .06), .09 + i * .165, .3, .13, .14)
            put("foot", P.tone(P.PALE, .7), q * (a - .18), 0, .12, .44, t + .1, .24)
        n = 17
        for i in range(n):                               # the ring
            an = math.pi * (i + .5) / n
            u, z = math.cos(an) * (a - .3), 2.42 + math.sin(an) * .62
            for f in (-1, 0, 1):
                key, c = k.pick(r, "brk", (0.64, 0.42, 0.30), (.7, .85, 1.0, 1.12))
                put(key, c, u, f * .15, z, .3, .145, .19, an - math.pi / 2)
        for j in range(5):                               # brickwork over it, up to a coping
            z = 2.62 + j * .17
            u = -a + (.1 if j % 2 else 0)
            while u < a - .05:
                w = min(.26, a - u)
                if math.hypot((u + w / 2) / (a - .2), (z - 2.42) / .72) > 1.02:
                    for f in (-1, 1):
                        key, c = k.pick(r, "brk", P.BRICK, (.7, .82, .94, 1.06))
                        put(key, c, u + w / 2, f * .13, z, w - .025, .24, .145)
                u += .26
        put("cope", P.tone(P.PALE, .78), 0, 0, 3.47, wide + .06, t + .12, .1)
        for i in range(9):
            g = r.choice([(0.33, 0.40, 0.22), (0.27, 0.33, 0.20)])
            k.blob("lf%d" % int(sum(g) * 90), g, at(-a + r.uniform(0, 1.0), -.2 + r.uniform(-.1, .1), 3.5 - r.random() * .8), (.3, .3, .24), i, .4, 7)
        put("sg1", (0.20, 0.30, 0.34), .1, -t / 2 - .04, 3.22, 1.5, .05, .3)
        for i in range(6):
            put("ink1", (0.82, 0.74, 0.56), -.45 + i * .2, -t / 2 - .075, 3.22 + r.uniform(-.03, .03), r.choice([.06, .13]), .02, r.choice([.07, .16]))
        k.rod("fr", P.IRON, at(0, 0, 3.0), at(0, 0, 2.62), .015, n=4)
        k.box("fr", P.IRON, at(0, 0, 2.6), (.24, .24, .05)); k.blob("glow_ln", (1.0, 0.70, 0.38), at(0, 0, 2.43), (.2, .2, .3), 1, .02, 10); k.box("fr", P.IRON, at(0, 0, 2.26), (.18, .18, .04))
    return go, ((.5, wide) if east else (wide, .5)), 3.6


def line(east, wide=3.2):
    """washing and wires from wall to wall over the lane"""
    def go(k, r):
        a = wide / 2

        def at(u, v, z):
            return (v, u, z) if east else (u, v, z)
        P.laundry(k, r, at(-a, -.7, 4.3), at(a, -.5, 4.5), .18, .95)
        P.laundry(k, r, at(-a, .7, 5.1), at(a, .9, 4.9), .2, .8)
        for i in range(4):
            k.wire(at(-a, -.2 + i * .3, 3.7 + i * .3), at(a, .1 + r.uniform(-.5, .5), 3.9 + r.uniform(-.2, 1.2)), r.uniform(.1, .3), .022, "wire%d" % (i % 3), [(0.12, 0.11, 0.12), (0.34, 0.16, 0.12), (0.20, 0.24, 0.25)][i % 3], 9)
    return go, (0, 0), 5.3


THINGS = {}                                              # name -> (draw, foot, height, seed)
for _i, _n in enumerate(LEANS):
    THINGS["al_%s_w" % _n] = lean(_n, "W", 200 + _i)
    THINGS["al_%s_s" % _n] = lean(_n, "S", 220 + _i)
THINGS["al_arch_n"], THINGS["al_arch_e"] = (*arch(False), 241), (*arch(True), 242)
THINGS["al_line_n"], THINGS["al_line_e"] = (*line(False), 243), (*line(True), 244)
UNDER = ["al_arch_n", "al_arch_e", "al_line_n", "al_line_e"]
GROUNDS = {"lane_n1": lambda k: lane(k, 1, False), "lane_n2": lambda k: lane(k, 2, False), "lane_e1": lambda k: lane(k, 3, True), "lane_e2": lambda k: lane(k, 4, True),
           "cut_tile": lambda k: floor(k, 5, "tile"), "cut_wood": lambda k: floor(k, 6, "wood"), "cut_shop": lambda k: floor(k, 9, "tile", True), "cut_room": lambda k: floor(k, 10, "wood", True), "cut_n": lambda k: stub(k, 7, False), "cut_e": lambda k: stub(k, 8, True)}
