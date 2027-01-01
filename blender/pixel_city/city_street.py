"""One Old Market street (Anchorhold) for the game: buildings, ground, street things and one house with three floors and a
cellar. All made in the cloud with bpy; city_parts.py holds the kit.

  python3 blender/pixel_city/city_street.py <out> piece,piece,... | all
  python3 blender/pixel_city/city_street.py <out> pack | walk

Pieces are made in metres round their own middle (x east, y north, z up); street_plan.py says where each stands.
"""
import math
import os
import random
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import bpy  # noqa: E402
import city_parts as P  # noqa: E402
import bpy  # noqa: E402
import town as T  # noqa: E402
import critters as C  # noqa: E402
import ship_shoot as S  # noqa: E402
import brask as BR  # noqa: E402
import ship_decks as D  # noqa: E402
import city_house as H  # noqa: E402
import city_alley as A  # noqa: E402
import city_alley_more as A2  # noqa: E402,F401

MPP, RANGE = float(os.environ.get("CITY_MPP", "0.06")), 24.0      # 0.02 = the close view (city_fine.py)
GRIME = dict(rust=-1.0, dust=.5, streak=.85, fade=.55, seed=3, splash=.8, fade_rgb=(0.66, 0.54, 0.42), streak_rgb=(0.24, 0.17, 0.14), dust_rgb=(0.58, 0.43, 0.31), rust_rgb=(0.42, 0.25, 0.16), bare_rgb=(0.52, 0.36, 0.26))
INDOOR = dict(GRIME, dust=.16, splash=-9.0, streak=.6, fade=.35, fade_rgb=(0.58, 0.47, 0.37))
W = P.WALLS


def fresh(wear=GRIME, seed=0):
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob, do_unlink=True)
    for me in list(bpy.data.meshes):
        bpy.data.meshes.remove(me)
    C.MATS.clear()
    for m in list(bpy.data.materials):
        bpy.data.materials.remove(m)
    C.HGT[0] = RANGE
    C.WEAR[0] = dict(wear, seed=wear["seed"] + seed) if wear else None
    b = T.B()
    return b, P.Kit(b)


def rect(w, d):
    return (-w / 2, -d / 2, w / 2, d / 2)


BLOCKS = {     # name: w, d, floors (heights), colours, bays, seed
    "low": dict(w=rect(11.5, 7.8), z=[0, 3.7], col=W["clay"], bays={("S", 0): ["gate", "shutter", "posters", "door"], ("W", 0): ["win", "posters"]}, seed=11, hut=(.75,.7), worn=.75),
    "slim": dict(w=rect(9.5, 10.8), z=[0, 3.5, 6.6, 9.7, 12.6], col=(W["rose"], W["rose"], W["bone"], W["bone"]), bays={("S", 0): ["shop", "door", "shutter"]}, seed=23, hut=(.8,.3), shack=(.32,.62,5.0,3.6), worn=.55),
    "arcade": dict(w=rect(12.6, 10.8), z=[0, 3.6, 6.9], col=(W["teal"], W["sand"]), bays={("S", 0): ["shop", "shop", "door", "shutter"], ("S", 1): ["balc", "win2", "cool", "balc"]}, seed=31, shack=(.3,.6,6.0,4.4), hut=(.84,.78), worn=.6),
    "corner": dict(w=rect(10, 10.8), z=[0, 3.5, 6.7, 9.9], col=(W["ochre"], W["ochre"], W["clay"]), bays={("S", 0): ["shutter", "shop", "posters"], ("W", 0): ["posters", "door", "win"]}, seed=47, hut=(.25,.75), worn=.6),
    "back1": dict(w=rect(17, 9), z=[0, 3.4, 6.5, 9.6, 12.7, 15.6], col=(W["sand"], W["sand"], W["bone"], W["sand"]), bays={}, seed=53, shack=(.7,.5,6.5,4.0), hut=(.14,.7), worn=.45),
    "back2": dict(w=rect(14, 9), z=[0, 3.4, 6.5, 9.6, 12.7], col=(W["blue"], W["blue"], W["bone"]), bays={}, seed=61, hut=(.5,.7), worn=.5),
    "back3": dict(w=rect(15, 9), z=[0, 3.4, 6.5, 9.6, 12.7, 15.8, 18.6], col=(W["clay"], W["rose"], W["rose"], W["ochre"]), bays={}, seed=71, shack=(.35,.5,6.0,4.2), hut=(.85,.6), worn=.5),
    "end": dict(w=rect(9, 15), z=[0, 4.2, 7.4, 10.5, 13.4], col=(W["bone"], W["ochre"]), bays={("W", 0): ["posters", "shop", "gate", "shutter", "door"]}, seed=83, hut=(.7,.2), shack=(.45,.7,5.0,5.0), worn=.5),
    "south1": dict(w=rect(17, 7), z=[0, 3.1], col=W["sand"], bays={}, seed=97, hut=False, shack=(.3,.5,4.5,3.2), worn=.7, full=1.0),
    "south2": dict(w=rect(14, 7), z=[0, 2.9], col=W["rose"], bays={}, seed=101, hut=(.2,.7), worn=.7, full=1.0),
    "south3": dict(w=rect(19, 8), z=[0, 3.2], col=W["ochre"], bays={}, seed=109, hut=False, shack=(.75,.55,5.5,3.6), worn=.7, full=1.0),
    "west": dict(w=rect(8, 11), z=[0, 3.3], col=W["bone"], bays={}, seed=113, hut=False, worn=.7, full=1.0),
}


def k_block(name):
    s = BLOCKS[name]
    b, k = fresh(seed=s["seed"] % 17)
    P.building(k, random.Random(s["seed"]), s)
    k.done()
    x0, y0, x1, y1 = s["w"]
    return b, (x1 - x0, y1 - y0), s["z"][-1]


ROOMS = {}


def k_house():
    b, k = fresh(seed=7)
    H.outside(k)
    k.done()
    return b, (2 * H.W2, 2 * H.D2), H.TOP


def k_floor(lv):
    b, k = fresh(seed=7)

    def wear(indoor):
        C.WEAR[0] = INDOOR if indoor else dict(GRIME, seed=GRIME["seed"] + 7)

    def clip(o, top):
        n = set(bpy.data.objects)
        o.done()
        for q in [q for q in bpy.data.objects if q not in n]:
            if D.clip(q, [((0, 0, top), (0, 0, 1))]) is None and q in b.glow:
                b.glow.remove(q)
    ROOMS[lv] = H.cut(b, k, lv, clip, wear)
    b.glow = [o for o in b.glow if o.name in bpy.data.objects]
    b.root.location.z = -H.FL["c"] if lv in "c0" else 0.0          # (floors under the street: the picture stands higher, the game sets it down again)
    return b, None, H.TOP


# walls on an alley (Grigor 12-31, more back alleys): no shop fronts or awnings in the way of what leans there
for _n, _f in {"low": "W", "slim": "W", "back1": "SW", "back2": "SW", "back3": "SW", "south1": "SW", "south2": "SW", "south3": "SW"}.items():
    BLOCKS[_n]["plain"] = _f
KINDS = {n: (lambda n=n: k_block(n)) for n in BLOCKS}


# ------------------------------------------------------------------ what stands about in the street
def thing(fn, foot, h, seed):
    def go():
        b, k = fresh(dict(GRIME, dust=.35), seed % 13)
        fn(k, random.Random(seed))
        k.done()
        return b, foot, h
    return go


def t_pole(k, r):
    """the pole everybody has tapped"""
    k.rod("pole", (0.34, 0.26, 0.21), (0, 0, 0), (.12, 0, 7.4), .15, .11, 9)
    for z, w in ((6.8, 2.2), (6.1, 1.7)):
        k.box("pole", (0.30, 0.23, 0.19), (.1, 0, z), (.12, w, .14))
        for q in (-.42, -.2, .2, .42):
            k.cyl("ins", (0.56, 0.52, 0.44), (.1, q * w, z + .07), .06, .16, 7)
    for i in range(3):
        k.cyl("trf", (0.38, 0.42, 0.41), (-.32 + .1 * i, -.42 + i * .42, 4.7), .22, .85, 12)
    k.box("fr", P.IRON, (.05, 0, 4.66), (.7, 1.5, .07))
    for i in range(16):
        a, z = r.uniform(0, 6.28), r.uniform(4.0, 6.8)
        k.wire((.1 + math.cos(a) * .12, math.sin(a) * .12, z), (math.cos(a) * r.uniform(.3, .75), math.sin(a) * r.uniform(.3, .75), z - r.uniform(.2, 1.4)), -.1, .02, "wire%d" % (i % 3), [(0.12, 0.11, 0.12), (0.34, 0.16, 0.12), (0.20, 0.24, 0.25)][i % 3], 5)
    for i in range(3):
        k.box("meter", tone_(P.TIN, .75 + i * .12), (-.02, -.2, 1.5 + i * .55), (.3, .2, .46))
    for i in range(6):
        c = r.choice(P.CLOTHS + [P.PALE])
        k.box("po%d" % int(sum(c) * 90), c, (.0 + r.uniform(-.05, .05), -.16, .9 + r.uniform(0, 1.2)), (.26, .02, .36), (0, r.uniform(-.2, .2), 0))
    k.box("glow_l", P.LAMP, (-.75, -.3, 5.35), (.3, .16, .07)); k.rod("fr", P.IRON, (.05, 0, 5.7), (-.75, -.3, 5.45), .035, n=5)


def tone_(c, k):
    return P.tone(c, k)


def t_heap(k, r):
    P.sacks(k, r, 0, 0, 15, 0, 1.2)
    P.crate(k, r, 1.0, -.5, 0, .5); k.box("cl_h1", P.CLOTHS[2], (-.7, -.8, .15), (.7, .5, .25), (0, 0, .4))
    for i in range(26):
        c = r.choice([P.PALE, P.TIN, P.RUST, P.CLOTHS[1], P.CLOTHS[0]])
        k.box("lit%d" % int(sum(c) * 90), c, (r.uniform(-1.8, 1.8), r.uniform(-1.5, 1.2), .04), (r.uniform(.08, .3), r.uniform(.06, .2), .06), (0, 0, r.uniform(0, 3)))


def t_sofa(k, r):
    c = (0.50, 0.26, 0.21)
    k.box("so", c, (0, 0, .28), (1.9, .85, .34)); k.box("so2", P.tone(c, .85), (0, .36, .62), (1.9, .2, .6), (-.12, 0, 0))
    for q in (-1, 1):
        k.box("so2", P.tone(c, .8), (q * .95, 0, .42), (.2, .85, .5))
    for q in (-.45, .45):
        k.blob("so3", P.tone(c, 1.15), (q, -.05, .48), (.9, .8, .22), q, .06, 10)
    k.blob("foam", (0.70, 0.60, 0.42), (.62, -.2, .58), (.3, .24, .12), 1, .4, 7)
    P.crate(k, r, -1.5, -.2, 0, .5); k.rod("bw", (0.30, 0.42, 0.30), (-1.5, -.2, .4), (-1.5, -.2, .66), .05, .03, 7)
    k.rod("tyre", (0.16, 0.15, 0.15), (1.6, -.3, 0), (1.6, -.3, .2), .36, n=14)


def t_cart(k, r):
    """the skewer cart: coals, a roof of tin and cloth, everything it owns hung on it"""
    k.box("ct", (0.46, 0.26, 0.20), (0, 0, .62), (2.1, .95, .6)); k.box("ctt", P.tone(P.TIN, .9), (0, 0, .94), (2.2, 1.05, .05))
    k.box("glow_f", (1.0, .45, .18), (-.4, -.05, .975), (1.1, .5, .03)); k.box("fr", P.IRON, (-.4, -.05, 1.0), (1.2, .04, .03))
    for i in range(7):
        k.box("skw", (0.55, 0.30, 0.18), (-.85 + i * .15, -.05, 1.03), (.05, .62, .05))
    for x in (-.8, .8):
        for y in (-.5, .5):
            k.rod("tyre", (0.16, 0.15, 0.15), (x, y, .3), (x, y + .07 * (1 if y > 0 else -1), .3), .3, n=14)
    for x in (-1, 1):
        for y in (-.45, .45):
            k.rod("pole", P.WOOD, (x, y, .9), (x, y, 2.2), .035, n=5)
    for i in range(6):
        c = (P.CLOTHS[0], P.CLOTHS[5])[i % 2]
        k.grid("cl_a%d" % int(sum(c) * 90), c, lambda u, v, i=i: (-1.3 + (i + u) * 2.6 / 6, -.85 + 1.7 * v, 2.2 + .32 * math.sin(v * math.pi) - .03 * math.sin(u * math.pi)), 3, 8)
    for i in range(6):
        c = r.choice(P.CLOTHS + [P.TIN])
        k.rod("bw%d" % int(sum(c) * 90), c, (.45 + (i % 3) * .2, -.25 + (i // 3) * .3, .97), (.45 + (i % 3) * .2, -.25 + (i // 3) * .3, 1.15), .07, .08, 7)
    k.blob("glow_ln", (0.95, 0.50, 0.26), (-1.05, -.6, 1.75), (.24, .24, .32), 1, .02, 8)
    for x in (-1.9, 1.75):
        k.cyl("stool", (0.24, 0.36, 0.36), (x, -.7, 0), .18, .45, 10)


def t_scoot(k, r):
    """a delivery scooter that has been mended with everything"""
    for x in (-.6, .62):
        k.rod("tyre", (0.14, 0.13, 0.14), (x, -.05, .27), (x, .05, .27), .27, n=16); k.rod("tin_p", P.TIN, (x, -.06, .27), (x, .06, .27), .1, n=9)
    c = (0.24, 0.42, 0.44)
    k.blob("sc", c, (-.35, 0, .55), (.95, .42, .5), 2, .05, 12); k.box("sc", c, (.18, 0, .3), (.6, .36, .08)); k.box("sc2", P.CLOTHS[2], (.5, 0, .7), (.1, .44, .75), (0, .22, 0))
    k.box("dark", P.DARK, (-.3, 0, .82), (.75, .3, .1)); k.rod("fr", P.IRON, (.58, 0, .3), (.42, 0, 1.08), .035, n=6); k.rod("fr", P.IRON, (.42, -.32, 1.08), (.42, .32, 1.08), .03, n=6)
    P.crate(k, r, -.78, 0, .72, .5, .5, 0); k.box("cl_x", P.CLOTHS[0], (-.78, 0, 1.24), (.46, .46, .06))


def t_skip(k, r):
    c = (0.42, 0.40, 0.30)
    for y, w in ((-.75, 1), (.75, 1)):
        k.box("skp", c, (0, y, .6), (2.8, .08, 1.0), (.1 * (-1 if y < 0 else 1), 0, 0))
    for x in (-1.4, 1.4):
        k.box("skp", c, (x, 0, .6), (.08, 1.5, 1.0))
    for i in range(6):
        k.box("skpr", P.tone(c, .75), (-1.25 + i * .5, -.85, .6), (.08, .08, 1.0), (.1, 0, 0))
    k.box("dark", P.DARK, (0, 0, .5), (2.7, 1.4, .8))
    P.sacks(k, r, -.5, 0, 8, .75, .6); P.sacks(k, r, .7, .1, 6, .7, .5)
    for i in range(6):
        key, q = k.pick(r, "plank", P.WOOD, (.7, .9, 1.1))
        k.box(key, q, (r.uniform(-1, 1), r.uniform(-.4, .4), 1.1), (r.uniform(.9, 1.7), .14, .05), (r.uniform(-.4, .4), r.uniform(-.5, .5), r.uniform(0, 3)))
    P.sacks(k, r, 1.9, -.5, 5, 0, .4)


def t_stall(cols, seed):
    def go(k, r):
        """a stall: trays, hanging goods, a roof of three different cloths"""
        k.box("plank0", P.tone(P.WOOD, .75), (0, 0, .42), (3.2, 1.2, .8)); k.box("plank2", P.WOOD, (0, -.1, .86), (3.4, 1.5, .07))
        for i in range(8):
            for j in range(3):
                c = r.choice(cols)
                x, y = -1.45 + i * .415, -.62 + j * .46
                k.box("plank1", P.tone(P.WOOD, 1.15), (x, y, .93 + j * .07), (.4, .43, .08), (.12, 0, 0))
                for q in range(7):
                    k.blob("fr%d" % int(sum(c) * 90), P.tone(c, r.choice([.84, 1, 1.14])), (x + r.uniform(-.14, .14), y + r.uniform(-.16, .16), 1.02 + j * .07), (.17, .17, .15), q, .12, 6)
        for x in (-1.75, 1.75):
            for y, h in ((-1.0, 2.25), (.7, 2.7)):
                k.rod("pole", P.WOOD, (x, y, 0), (x, y, h), .045, n=6)
        for i in range(4):
            c = r.choice(P.CLOTHS)
            P.L.cloth(k, "cl_t%d" % int(sum(c) * 90), c, (-2 + i, -1.25, 2.2), (-1 + i, -1.25, 2.2), (-1 + i, .85, 2.72), (-2 + i, .85, 2.72), sag=.12, seed=i)
            k.box("cl_t%d" % int(sum(c) * 90), c, (-1.5 + i, -1.26, 2.08), (.98, .02, .24))
        for i in range(9):
            c = r.choice(cols + P.CLOTHS)
            x = -1.5 + i * .37
            k.rod("wire0", (0.12, 0.11, 0.12), (x, -.95, 2.2), (x, -.95, 1.9), .01, n=4); k.blob("hg%d" % int(sum(c) * 90), c, (x, -.95, 1.78), (.18, .16, r.uniform(.24, .42)), i, .2, 7)
        P.crate(k, r, -2.2, -.4, 0, .55); P.crate(k, r, -2.2, .3, 0, .6); P.sacks(k, r, 2.3, .1, 4, 0, .3); P.drum(k, r, 2.2, -.7)
    return thing(go, (4.6, 2.4), 2.8, seed)


def t_span(k, r):
    """wires, washing and a string of lamps from one side of the street to the other"""
    for i in range(5):
        x = -1.6 + i * .8
        k.wire((x, -4.6, 3.4 + .1 * i), (x + r.uniform(-1, 1), 4.2, 5.6 + r.uniform(-.8, .9)), r.uniform(.3, .8), .025, "wire%d" % (i % 3), [(0.12, 0.11, 0.12), (0.34, 0.16, 0.12), (0.20, 0.24, 0.25)][i % 3], 12)
    P.laundry(k, r, (-.9, -4.4, 3.9), (.2, 4.2, 6.2), .5, .7)
    q = k.wire((1.6, -4.6, 3.3), (2.2, 4.2, 4.9), .6, .018, "wire0", n=16)
    for i in range(1, 16):
        k.blob("glow_b%d" % (i % 2), ((1.0, .66, .34), (0.95, 0.42, 0.26))[i % 2], tuple(q[i] - P.Vector((0, 0, .12))), (.17, .17, .24), 1, .02, 6)


def t_pile(k, r):
    """goods waiting for somebody"""
    for i in range(9):
        P.crate(k, r, -.9 + (i % 3) * .72, -.3 + (i // 6) * .1 + (i % 2) * .35, (i // 3) * .5, r.uniform(.5, .66), .48, None, r.choice([P.WOOD, (0.30, 0.40, 0.42), (0.50, 0.30, 0.22)]))
    P.drum(k, r, 1.5, .1); P.drum(k, r, 1.6, -.6, lying=True); P.L.cloth(k, "cl_tp", P.CLOTHS[3], (-1.3, -.6, 1.2), (.4, -.6, 1.3), (.5, .5, 1.62), (-1.2, .5, 1.6), sag=.12)


THINGS = {"pole": thing(t_pole, (.6, .6), 7.4, 1), "heap": thing(t_heap, (3.2, 2.4), 1.2, 2), "sofa": thing(t_sofa, (3.6, 1.1), .9, 3), "cart": thing(t_cart, (2.4, 1.2), 2.5, 4),
          "scoot": thing(t_scoot, (1.8, .6), 1.3, 5), "skip": thing(t_skip, (4.2, 2.0), 1.5, 6), "pile": thing(t_pile, (3.2, 1.4), 1.7, 7),
          "stall1": t_stall([(0.72, 0.34, 0.16), (0.70, 0.56, 0.22), (0.40, 0.46, 0.20), (0.56, 0.20, 0.18)], 8), "stall2": t_stall([(0.34, 0.42, 0.46), (0.52, 0.34, 0.24), (0.60, 0.56, 0.46), (0.26, 0.26, 0.30)], 9),
          "span": thing(t_span, (0, 0), 6.4, 10)}
for _n, _f in THINGS.items():
    KINDS[_n] = _f


def k_ground():
    """the street itself: old slabs, trenches dug and filled again, a gutter that never dries, what people drop"""
    b, k = fresh(dict(GRIME, dust=.34, fade=.5, splash=.75, fade_rgb=(0.56, 0.45, 0.35)))
    C.HGT[0] = .6
    r = random.Random(5)
    X0, X1 = -37.0, 37.0
    N = P.noise.noise
    V = P.Vector
    dirt = (0.52, 0.40, 0.30)

    def bed(x0, x1, y0, y1, seed):
        def f(u, v):
            x, y = x0 + (x1 - x0) * u, y0 + (y1 - y0) * v
            e = .5 * N(V((x * .5, y * .5, seed)))
            return (x + (e if u in (0, 1) else 0), y + (e if v in (0, 1) else 0), .012 + .012 * N(V((x * .9, y * .9, seed))))
        k.grid("dirt", dirt, f, int((x1 - x0) * 1.5), int((y1 - y0) * 1.5))
    bed(X0, X1, -9.0, 4.6, 1)
    bed(-20.9, -17.1, 4, 16, 2)
    bed(20.7, 24.2, 4, 16, 3)

    def slab(x, y, w, d, cols, z=.03, lost=.3):
        q = N(V((x * .22, y * .3, 7))) + .5 * N(V((x * .9, y * .9, 2)))
        if q > lost:
            return
        key, c = k.pick(r, "slb%d" % int(sum(cols) * 90), cols, (.78, .87, .95, 1.03, 1.1))
        k.box(key, c, (x, y, z + r.uniform(-.008, .008)), (w - .05, d - .05, .05), (r.uniform(-.01, .01), r.uniform(-.01, .01), r.uniform(-.02, .02)))
    y = -3.0
    while y < 3.0:                                                       # the road: big worn slabs, no two rows alike
        d = r.uniform(.55, .85)
        x = X0 + r.uniform(0, .6)
        while x < X1:
            w = r.uniform(.6, 1.3)
            slab(x + w / 2, y + d / 2, w, d, (0.50, 0.43, 0.36))
            x += w
        y += d
    for yy, n in ((3.55, 2), (-3.75, 2)):                                 # the footways, smaller stones
        for j in range(n):
            x = X0 + r.uniform(0, .4)
            while x < X1:
                w = r.uniform(.4, .62)
                slab(x + w / 2, yy + (j - .5) * .5, w, .5, (0.58, 0.48, 0.38), .07, .38)
                x += w
    for ky in (3.06, -3.2):
        x = X0
        while x < X1:
            w = r.uniform(.9, 1.4)
            if r.random() > .06:
                k.box("kerb%d" % r.randrange(3), P.tone((0.62, 0.54, 0.44), r.uniform(.82, 1.05)), (x + w / 2, ky, .07), (w - .04, .2, .12), (0, 0, r.uniform(-.015, .015)))
            x += w
    k.box("gut", (0.25, 0.23, 0.22), (0, 2.82, .055), (X1 - X0, .3, .01))
    for i in range(90):                                                   # wet
        x = r.uniform(X0, X1)
        k.cyl("wet%d" % (i % 2), ((0.21, 0.24, 0.25), (0.27, 0.27, 0.27))[i % 2], (x, 2.82 + r.uniform(-.16, .1), .058 + i * .00005), r.uniform(.1, .34), .003, 12)
    for px, py, s in ((-27, .6, 1.1), (-12.4, -1.6, 1.3), (-3.0, 1.5, .8), (5.2, -.6, 1.2), (17.5, 1.0, 1.4), (28.6, -1.2, 1.0), (-19, 7, .9), (22.4, 9, .8)):
        for i in range(9):
            a, q = r.uniform(0, 6.28), r.uniform(0, s)
            k.cyl("mud", (0.33, 0.26, 0.21), (px + math.cos(a) * q * 1.3, py + math.sin(a) * q * .7, .056), r.uniform(.3, .62) * s, .003, 14)
        for i in range(7):
            a, q = r.uniform(0, 6.28), r.uniform(0, s * .7)
            k.cyl("pud", (0.30, 0.36, 0.39), (px + math.cos(a) * q * 1.2, py + math.sin(a) * q * .55, .06 + i * .0002), r.uniform(.2, .46) * s, .003, 14)
    for x0, x1, yy, w in ((-34, -21, -1.4, .9), (-9, 6, .4, .8), (11, 33, -1.9, 1.0)):   # trenches, filled by somebody in a hurry
        x = x0
        while x < x1:
            q = r.uniform(.8, 2.2)
            k.box("asp%d" % r.randrange(3), P.tone((0.29, 0.27, 0.27), r.uniform(.85, 1.2)), (x + q / 2, yy + r.uniform(-.05, .05), .058), (q + .03, w * r.uniform(.9, 1.1), .02))
            x += q
    for x, yy in ((-8, .1), (13.4, .9)):
        k.box("asp1", (0.29, 0.27, 0.27), (x, yy, .057), (.8, 5.4, .02), (0, 0, .05))
    for x, yy in ((-24, .9), (-6.2, -1.2), (9.6, 1.3), (26, .4)):          # covers and grates
        k.cyl("iron_c", (0.30, 0.28, 0.27), (x, yy, .05), .36, .03, 18); k.cyl("iron_d", (0.22, 0.20, 0.20), (x, yy, .08), .27, .004, 14)
        for i in range(6):
            k.box("fr", P.IRON, (x + 3.2 + i * .1, 2.8, .07), (.05, .34, .03))
    for i in range(130):                                                  # oil, soot, spilt things
        x, yy, s = r.uniform(X0, X1), r.uniform(-3.8, 3.9), r.uniform(.08, .4)
        c = r.choice([(0.27, 0.22, 0.20), (0.38, 0.29, 0.23), (0.34, 0.24, 0.18)])
        k.cyl("oil%d" % int(sum(c) * 90), c, (x, yy, .0605 + i * .00003), s, .002, 10)
    for q in (-1.9, -.5):                                                 # wheels have worn two lines
        x = X0
        while x < X1:
            w = r.uniform(.5, 1.6)
            if r.random() < .6:
                k.box("rut", (0.40, 0.33, 0.27), (x + w / 2, q + .16 * math.sin(x * .2) + r.uniform(-.03, .03), .0615), (w, .2, .002), (0, 0, .03 * math.cos(x * .2)))
            x += w
    for i in range(9):                                                    # a line somebody painted once
        k.box("pnt", (0.62, 0.52, 0.30), (r.uniform(-3, 9), 2.4 + r.uniform(-.02, .02), .0625), (r.uniform(.2, .9), .1, .002))
    for i in range(620):
        x, yy = r.uniform(X0, X1), r.choice([r.uniform(-8.6, 4.2), r.gauss(2.8, .4), r.gauss(-3.7, .6)])
        c = r.choice([P.PALE, P.PALE, P.TIN, P.RUST, (0.30, 0.25, 0.22), P.CLOTHS[0], P.CLOTHS[1], (0.66, 0.60, 0.50)])
        k.box("lit%d" % int(sum(c) * 90), c, (x, yy, .085), (r.uniform(.06, .26), r.uniform(.05, .18), .03), (0, 0, r.uniform(0, 3)))
    for i in range(260):
        x, yy = r.uniform(X0, X1), r.uniform(-8.6, 4.3)
        k.blob("stn%d" % (i % 3), P.tone((0.50, 0.40, 0.31), (.8, 1, 1.2)[i % 3]), (x, yy, .06), (r.uniform(.08, .24),) * 2 + (.12,), i, .3, 6)
    for i in range(70):                                                   # weeds where nobody treads
        x, yy = r.uniform(X0, X1), r.choice([r.uniform(-8.6, -4.2), 4.15, -3.35])
        g = r.choice([(0.42, 0.42, 0.22), (0.54, 0.46, 0.27), (0.32, 0.38, 0.20)])
        for j in range(5):
            k.rod("wd%d" % int(sum(g) * 90), g, (x, yy, .02), (x + r.uniform(-.2, .2), yy + r.uniform(-.2, .2), r.uniform(.14, .34)), .025, .008, 4)
    k.done()
    return b, None, .6




def k_yard():
    """trodden earth between and behind the houses, laid as often as a block is big: puddles, planks, slabs somebody saved"""
    b, k = fresh(dict(GRIME, dust=.34, fade=.5, splash=.75, fade_rgb=(0.56, 0.45, 0.35)))
    C.HGT[0] = .6
    r = random.Random(9)
    N, V = P.noise.noise, P.Vector

    def f(u, v):
        a, q = u * 2 * math.pi, 1 + .10 * N(V((math.cos(u * 2 * math.pi) * 2, math.sin(u * 2 * math.pi) * 2, 4)))
        x, y = math.cos(a), math.sin(a)
        m = max(abs(x), abs(y)) ** .8                                   # a square with its corners rubbed off
        x, y = x / m * 14.5 * q * v, y / m * 9.5 * q * v
        return x, y, .012 + .012 * N(V((x * .9, y * .9, 1)))
    k.grid("dirt", (0.52, 0.40, 0.30), f, 60, 16)
    for i in range(60):
        x, y, s = r.uniform(-11, 11), r.uniform(-7, 7), r.uniform(.2, 1.1)
        c = r.choice([(0.45, 0.34, 0.26), (0.56, 0.44, 0.33), (0.40, 0.31, 0.24)])
        k.cyl("oil%d" % int(sum(c) * 90), c, (x, y, .03 + i * .00006), s, .002, 14)
    for px, py, s in ((-6, 3.4, 1.0), (5.4, -3.2, 1.3), (8.8, 4.6, .8)):
        for i in range(7):
            a, q = r.uniform(0, 6.28), r.uniform(0, s)
            k.cyl("mud", (0.33, 0.26, 0.21), (px + math.cos(a) * q * 1.3, py + math.sin(a) * q * .7, .038), r.uniform(.3, .6) * s, .003, 14)
            k.cyl("pud", (0.30, 0.36, 0.39), (px + math.cos(a) * q * .8, py + math.sin(a) * q * .4, .042 + i * .0002), r.uniform(.2, .44) * s, .003, 14)
    for i in range(34):
        key, c = k.pick(r, "slb", (0.52, 0.44, 0.36), (.78, .9, 1.05))
        k.box(key, c, (r.uniform(-9, 9), r.uniform(-5, 5), .03), (r.uniform(.5, 1.0), r.uniform(.4, .7), .05), (r.uniform(-.04, .04), r.uniform(-.04, .04), r.uniform(-.3, .3)))
    for i in range(14):
        key, c = k.pick(r, "plank", P.WOOD, (.7, .9, 1.1))
        k.box(key, c, (r.uniform(-10, 10), r.uniform(-6, 6), .06), (r.uniform(.9, 2.2), .16, .04), (0, 0, r.uniform(0, 3)))
    for i in range(240):
        c = r.choice([P.PALE, P.TIN, P.RUST, (0.30, 0.25, 0.22), P.CLOTHS[0], P.CLOTHS[1]])
        k.box("lit%d" % int(sum(c) * 90), c, (r.uniform(-11.5, 11.5), r.uniform(-7, 7), .06), (r.uniform(.06, .26), r.uniform(.05, .18), .03), (0, 0, r.uniform(0, 3)))
    for i in range(50):
        x, y = r.uniform(-12, 12), r.uniform(-7.4, 7.4)
        g = r.choice([(0.42, 0.42, 0.22), (0.54, 0.46, 0.27), (0.32, 0.38, 0.20)])
        for j in range(5):
            k.rod("wd%d" % int(sum(g) * 90), g, (x, y, .02), (x + r.uniform(-.2, .2), y + r.uniform(-.2, .2), r.uniform(.14, .34)), .025, .008, 4)
    k.done()
    return b, None, .6


# what Halden's streets have too, drawn again with this street's dirt: one set of pictures for the whole street, sharp close up
def shared(n):
    def f():
        import market, street, yards  # noqa: E401,F401
        b, _k = fresh(seed=len(n))
        h = T.KINDS[n][0](b)[0]
        return b, T.KINDS[n][2:4], h
    return f


SHARED = ["mkt_foodcart", "mkt_barrels", "mkt_lanterns", "mkt_tarpstack", "mkt_notice", "st_tap", "st_bikes", "st_tyres", "st_bins", "st_kiosk", "st_bench", "yd_tub", "yd_spools"]
KINDS.update({n: shared(n) for n in SHARED})


def low(fn, seed):
    def go():
        b, k = fresh(dict(GRIME, dust=.22, fade=.35, splash=.75, fade_rgb=(0.56, 0.45, 0.35)), seed)
        C.HGT[0] = .6
        fn(k)
        k.done()
        return b, None, .6
    return go


KINDS.update({n: thing(*v) for n, v in A.THINGS.items()})
KINDS.update({n: low(f, i) for i, (n, f) in enumerate(A.GROUNDS.items())})
KINDS["ground"] = k_ground
KINDS["yard"] = k_yard
KINDS["house"] = k_house
KINDS.update({"house_" + lv: (lambda lv=lv: k_floor(lv)) for lv in H.ORDER})


def make(sc, tmp, out, name):
    b, foot, h = KINDS[name]()
    bpy.context.view_layer.update()
    objs = [o for o in b.root.children_recursive if o.type == "MESH"]
    w, hh, up, rt = BR.fit(objs, MPP)
    r = S.shoot(b, sc, tmp, w, hh, MPP, up, rt, ao=1.4, dark=.36)
    card = None
    if foot:
        fw, fd = foot[0] + 3.0, foot[1] + 3.0
        card = S.height_card(sc, tmp, fw, fd, .12)
    more = {"fw": foot[0], "fd": foot[1]} if foot else {}
    if card is not None:
        more.update(card=card, cw=fw, cd=fd)
    BR.keep(out, name, r, h=h, **more)


GAME = os.path.join(HERE, "..", "..", "godot-game", "game", "pixel", "city")
# what he can do on each storey: (storey, x, y, name) must be reached from the street
SPOTS = [("0", 0.2, -1.6, "counter"), ("0", -6.6, 2.6, "booths"), ("1", 0.6, 1.2, "bed"), ("1", 5.2, -2.6, "ward"), ("2", -5.6, -2.0, "west rooms"), ("2", 4.6, -1.0, "east rooms"), ("c", 3.2, 0.0, "table"), ("c", -5.6, -2.0, "west end")]


def walk():
    """floor maps, lamps and stairs of the house -> pixel/city/"""
    import json
    from PIL import Image
    for lv in H.ORDER:
        k_floor(lv)
    maps, ids = H.walk_map(ROOMS)
    bad = H.reach(maps, ids, SPOTS)
    os.makedirs(GAME, exist_ok=True)
    for lv, im in maps.items():
        Image.fromarray(im).save(os.path.join(GAME, "low_kettle_%s.png" % lv))
    js = {"w": H.NX, "h": H.NZ, "res": H.RES, "x0": H.X0, "z0": H.Z0, "g_m": H.GM, "g0": H.G0, "half": [H.W2, H.D2], "door": [H.DOOR[0], H.D2, H.DOOR[1]],
          "floors": [{"id": lv, "y": H.FL[lv], "map": "res://pixel/city/low_kettle_%s.png" % lv, "cut": "city_house_" + lv, "dy": -(-H.FL["c"]) if lv in "c0" else 0.0,
                      "lamps": [[round(float(v), 2) for v in (q[0], -q[1], q[2] + H.FL[lv], *q[3:])] for q in ROOMS[lv].lamps]} for lv in H.ORDER],
          "stairs": [{"id": ids[n], "name": n, "lo": v[0], "hi": v[1], "x": [v[2], v[3]], "z": [-H.Y1, -H.Y0], "up": H.UPHILL[n]} for n, v in H.STAIRS.items()]}
    json.dump(js, open(os.path.join(GAME, "low_kettle.json"), "w"), indent=1)
    return bad


# ------------------------------------------------------------------ into the game
TOPS = 4.0                                                 # what is lower casts its shadow from the same picture, just finer steps


TONE = {"mkt_tarpstack": .66}                              # bone-white things burn out in the evening sun


def cell(f):
    z = dict(np.load(f))
    k = TONE.get(os.path.basename(f)[:-4], 1)
    z["col"] = z["col"].copy()
    z["col"][..., :3] = (z["col"][..., :3] * k).astype(np.uint8)
    return z


def pack(out):
    """cells -> pixel/city: two atlases (street and the opened house), one book, the shadow pictures"""
    import json
    from PIL import Image
    os.makedirs(os.path.join(GAME, "art", "top"), exist_ok=True)
    book = {"pieces": {}, "atlases": {}}
    cells = {f[:-4]: cell(os.path.join(out, "cells", f)) for f in sorted(os.listdir(os.path.join(out, "cells")))}
    for n in list(BLOCKS) + ["house"]:           # a building stands in the middle of its picture: its walls are found from there (piece_body, half_w)
        z = dict(cells[n])
        off = int(round(z["anchor"][0] * 2 - z["col"].shape[1]))
        if off:
            pad = ((0, 0), (0, off) if off > 0 else (-off, 0), (0, 0))
            z["col"], z["nh"] = np.pad(z["col"], pad), np.pad(z["nh"], pad)
            z["anchor"] = z["anchor"] + np.array([max(-off, 0), 0])
        cells[n] = z
    for atlas, names in (("look_city", [n for n in cells if not n.startswith("house_") and n not in GROUNDS]), ("look_city_ground", GROUNDS), ("city_cut", [n for n in cells if n.startswith("house_")])):
        cs = [{"name": n, "col": cells[n]["col"], "nh": cells[n]["nh"]} for n in names]
        wide = max(c["col"].shape[1] for c in cs)
        ci, ni, w, h = S.pack(cs, max(1024 if atlas == "look_city" else 704, (wide + 7) // 8 * 8))
        for q, im in (("col", ci), ("nh", ni)):
            Image.fromarray(im).save(os.path.join(GAME, "art", "%s_%s.png" % (atlas, q)))
        book["atlases"][atlas] = {"col": "res://pixel/city/art/%s_col.png" % atlas, "nh": "res://pixel/city/art/%s_nh.png" % atlas, "size": [w, h], "pack": "city"}
        print(atlas, w, h, "%.1f MB" % (w * h * 8 / 1e6))
        for c in cs:
            z, n = cells[c["name"]], "city_" + c["name"]
            d = {"kind": "interior" if atlas == "city_cut" else "building" if c["name"] in BLOCKS or c["name"] == "house" else "ground" if c["name"] in GROUNDS else "prop", "biomes": ["city"], "tech": "frontier", "wear": "worn", "mechanics": ["walk_under"] if c["name"] == "span" or c["name"] in A.UNDER else [], "sway": 0.0,
                 "height_m": C_RANGE.get(c["name"], RANGE), "real_height_m": float(z["h"]), "footprint_r": 0.0, "tint_slots": [], "states": {}, "m_per_px": MPP, "glow": True,
                 "anchor": [float(v) for v in z["anchor"]], "rect": c["rect"], "atlas": atlas, "source": "blender/pixel_city/city_street.py"}
            if "fw" in z and c["name"] in list(BLOCKS) + ["house"]:
                d["footprint_m"] = [float(z["fw"]), float(z["fd"])]
            if "card" in z:
                Image.fromarray(z["card"]).save(os.path.join(GAME, "art", "top", c["name"] + "_hb.png"))
                d["top"] = {"img": "res://pixel/city/art/top/%s_hb.png" % c["name"], "range": RANGE, "size": [float(z["cw"]), float(z["cd"])]}
            book["pieces"][n] = d
    json.dump(book, open(os.path.join(GAME, "city_pieces.json"), "w"), indent=1)
    return book


def pack_fine(out, fine, png):
    """the same cells drawn at CITY_MPP=0.02 (<fine>/cells), laid out as pack() laid the coarse ones, three times larger ->
    <png>/<atlas>_fine.png; tools/pack_city_fine.gd turns those into what the phone holds"""
    import json
    from PIL import Image
    book = json.load(open(os.path.join(GAME, "city_pieces.json")))
    os.makedirs(png, exist_ok=True)
    for atlas, a in book["atlases"].items():
        w, h = a["size"][0] * 3, a["size"][1] * 3
        im = np.zeros((h, w, 4), np.uint8)
        for n, d in book["pieces"].items():
            if d["atlas"] != atlas:
                continue
            f = os.path.join(fine, "cells", n[5:] + ".npz")
            if not os.path.exists(f):
                print("!! no fine picture, the coarse one stands in:", n)
                r = d["rect"]
                co = np.array(Image.open(os.path.join(GAME, "art", atlas + "_col.png")))[r[1]:r[1] + r[3], r[0]:r[0] + r[2]]
                im[r[1] * 3:(r[1] + r[3]) * 3, r[0] * 3:(r[0] + r[2]) * 3] = co.repeat(3, 0).repeat(3, 1)
                continue
            z = cell(f)
            c, r = z["col"], d["rect"]
            # both anchors are the same spot on the ground: that is what lines them up, not the cells' corners
            ox = r[0] * 3 + int(round(d["anchor"][0] * 3 - z["anchor"][0]))
            oy = r[1] * 3 + int(round(d["anchor"][1] * 3 - z["anchor"][1]))
            x0, y0 = max(r[0] * 3, ox), max(r[1] * 3, oy)
            x1, y1 = min((r[0] + r[2]) * 3, ox + c.shape[1]), min((r[1] + r[3]) * 3, oy + c.shape[0])
            im[y0:y1, x0:x1] = c[y0 - oy:y1 - oy, x0 - ox:x1 - ox]
        # the paint runs on past its edge, so the soft reading at an edge never picks up black
        on = im[..., 3] > 0
        rgb = im[..., :3].astype(np.float32)
        full = on.copy()
        for _ in range(6):
            s, k = np.zeros_like(rgb), np.zeros(on.shape, np.float32)
            for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
                m = np.roll(full, (dy, dx), (0, 1))
                s += np.roll(rgb, (dy, dx), (0, 1)) * m[..., None]
                k += m
            new = ~full & (k > 0)
            rgb[new] = s[new] / k[new][:, None]
            full |= new
        im[..., :3] = rgb
        Image.fromarray(im).save(os.path.join(png, atlas + "_fine.png"))
        print(atlas, w, h, "%.1f MB held" % (w * h / 1e6))


GROUNDS = ["ground", "yard"] + list(A.GROUNDS)
C_RANGE = {n: .6 for n in GROUNDS}


def main():
    out, what = sys.argv[1], sys.argv[2]
    if what == "walk":
        sys.exit(walk())
    if what == "pack":
        pack(out)
        return
    if what == "packfine":
        return pack_fine(out, sys.argv[3], sys.argv[4])
    os.makedirs(out, exist_ok=True)
    C.SS = T.SS = S.SS
    sc = C.reset()
    tmp = "/tmp/city_%d.exr" % os.getpid()
    for n in (KINDS if what == "all" else list(A.THINGS) + list(A.GROUNDS) if what == "alley" else what.split(",")):
        make(sc, tmp, out, n)


if __name__ == "__main__":
    main()
