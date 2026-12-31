"""More building shapes (Grigor 12-30: "expand on types of buildings"). Each is a plain base like the ones in town.py, plus a
SHAPE line telling layers.py where its walls, doors and windows are, so every style fits it at once. A shape can be made of
several wings (each a box with its own height and floor), or be round.
    bld_ell     an L: a house with a workshop wing towards the street      bld_long    a long hall, 20 m
    bld_tower   three rooms on top of each other, 6.4 m square            bld_step    a smaller storey set back on a terrace
    bld_court   three wings round a yard, 16 m                          bld_barn    a tall shed with a door a rover fits through
    bld_gate    two towers and a room over the road between them        bld_hut     one small room
    bld_stilt   a house up on posts, over water, snow or wet ground        bld_round   a round house, 9 m across
"""
import math

import town as T

C = T.C


def _raise(b, before, dz):
    for ob in list(b.root.children):
        if ob not in before:
            ob.location.z += dz


def _box(b, s, wall, seed, z0=0.0):
    x0, y0, x1, y1 = s["w"]
    before = set(b.root.children)
    T.prefab(b, (x0 + x1) / 2, (y0 + y1) / 2, x1 - x0, y1 - y0, s["h"], wall, seed, plinth=z0 == 0)
    for x, w, h in s.get("door", []):
        T.door(b, x, y0, w=w)
    for x, z, w, h in s.get("S", []):
        T.window(b, x, y0, z, w=w, h=h)
    for y, z, w, h in s.get("W", []):
        T.window(b, x0, y, z, w=w, h=h, face="W")
    if z0:
        _raise(b, before, z0)


ELL = {"wings": [
    {"w": (-7, -1, 7, 7), "h": 4.2, "door": [(-1.6, 1.1, 2.4)], "S": [(-4.8, 1.6, 1.4, 1.0)], "W": [(1.4, 1.6, 1.4, 1.0), (4.6, 1.6, 1.4, 1.0)]},
    {"w": (1.6, -7, 7, -1), "h": 3.5, "door": [], "S": [(4.3, 1.6, 2.0, 1.2)], "W": [(-4.4, 1.6, 1.4, 1.0)], "front": False, "small": True, "ridge": "y"}]}
TOWER = {"wings": [{"w": (-3.2, -3.2, 3.2, 3.2), "h": 9.4, "door": [(-0.9, 1.1, 2.4)], "S": [(1.5, 4.5, 1.0, 1.2), (-1.4, 4.5, 1.0, 1.2), (0.0, 7.6, 1.6, 1.2)],
                    "W": [(0.6, 1.6, 1.0, 1.0), (-1.0, 4.5, 1.0, 1.2), (0.0, 7.6, 1.6, 1.2)], "small": True}]}
LONG = {"wings": [{"w": (-10, -3.5, 10, 3.5), "h": 3.3, "door": [(-1.0, 1.6, 2.4)], "S": [(-7.6, 1.6, 1.4, 1.0), (-4.6, 1.6, 1.4, 1.0), (3.0, 1.6, 1.4, 1.0), (6.4, 1.6, 1.4, 1.0)],
                   "W": [(0.0, 1.6, 1.4, 1.0)]}]}
STEP = {"only": ["desert", "dune", "canyon"], "wings": [
    {"w": (-6.5, -5, 6.5, 5), "h": 3.9, "door": [(-3.4, 1.2, 2.4)], "S": [(0.4, 1.6, 1.4, 1.0), (3.6, 1.6, 1.4, 1.0)], "W": [(-1.6, 1.6, 1.4, 1.0), (2.2, 1.6, 1.4, 1.0)], "terrace": True},
    {"w": (-0.6, -1.6, 6.2, 4.7), "h": 3.0, "z0": 4.2, "door": [(1.0, 1.0, 2.3)], "S": [(3.8, 1.6, 1.2, 1.0)], "W": [(1.6, 1.6, 1.2, 1.0)], "front": False, "small": True, "feet": False}]}
STILT = {"wings": [{"w": (-4.6, -3.4, 4.6, 3.4), "h": 3.1, "z0": 2.3, "door": [(-1.8, 1.1, 2.4)], "S": [(1.4, 1.6, 1.4, 1.0)], "W": [(0.0, 1.6, 1.4, 1.0)],
                    "front": False, "feet": False, "small": True}]}
COURT = {"wings": [
    {"w": (-8, 1.2, 8, 7), "h": 4.0, "door": [(0.0, 1.3, 2.4)], "S": [(-2.2, 1.6, 1.2, 1.0), (2.2, 1.6, 1.2, 1.0)], "W": [(4.0, 1.6, 1.4, 1.0)]},
    {"w": (-8, -6, -3.4, 1.2), "h": 3.4, "door": [], "S": [(-5.7, 1.6, 1.6, 1.0)], "W": [(-3.8, 1.6, 1.4, 1.0), (-0.6, 1.6, 1.4, 1.0)], "front": False, "small": True, "ridge": "y"},
    {"w": (3.4, -6, 8, 1.2), "h": 3.4, "door": [], "S": [(5.7, 1.6, 1.6, 1.0)], "W": [(-3.4, 1.6, 1.4, 1.0)], "front": False, "small": True, "ridge": "y"}]}
BARN = {"wings": [{"w": (-7, -4.5, 7, 4.5), "h": 5.4, "door": [(-2.0, 4.4, 4.2), (4.6, 1.1, 2.4)], "S": [(4.6, 4.1, 1.4, 0.8)], "W": [(0.0, 3.6, 1.6, 1.0)]}]}
GATE = {"wings": [
    {"w": (-6.4, -2.6, -2.2, 2.6), "h": 6.6, "door": [(-4.3, 1.1, 2.4)], "S": [(-4.3, 4.9, 1.2, 1.1)], "W": [(0.0, 1.6, 1.0, 1.0), (0.0, 4.9, 1.2, 1.1)], "front": False, "small": True},
    {"w": (2.2, -2.6, 6.4, 2.6), "h": 6.6, "door": [(4.3, 1.1, 2.4)], "S": [(4.3, 4.9, 1.2, 1.1)], "W": [], "front": False, "small": True},
    {"w": (-2.2, -2.0, 2.2, 2.0), "h": 2.7, "z0": 3.9, "door": [], "S": [(-0.9, 1.4, 1.1, 1.0), (0.9, 1.4, 1.1, 1.0)], "W": [], "front": False, "feet": False, "small": True}]}
HUT = {"wings": [{"w": (-2.2, -1.8, 2.2, 1.8), "h": 2.8, "door": [(-0.8, 1.0, 2.2)], "S": [(1.1, 1.5, 0.9, 0.8)], "W": [(0.0, 1.5, 1.0, 0.8)], "small": True, "front": False}]}
ROUND = {"round": 4.6, "h": 3.0, "door": [(0.0, 1.2, 2.4)], "win": [-38, -142, 180]}          # windows by angle, degrees


def k_ell(b):
    _box(b, ELL["wings"][0], T.ALLOY2, 71)
    _box(b, ELL["wings"][1], T.OCHRE, 72)
    return 4.8, 7.5


def k_tower_house(b):
    _box(b, TOWER["wings"][0], T.ALLOY, 73)
    for z in (3.15, 6.2):
        b.box((0, 0, z), (6.5, 6.5, .16), b.m("band", T.GRAPHITE))
    return 9.9, 4.2


def k_long(b):
    _box(b, LONG["wings"][0], T.ALLOY2, 74)
    return 4.0, 8.0


def k_step(b):
    _box(b, STEP["wings"][0], T.ALLOY2, 75)
    _box(b, STEP["wings"][1], T.ALLOY, 76, STEP["wings"][1]["z0"])
    return 7.8, 7.0


def k_stilt(b):
    s = STILT["wings"][0]
    _box(b, s, T.ALLOY2, 77, s["z0"])
    wd, dk = b.m("post", (0.40, 0.31, 0.22)), b.m("deck", (0.52, 0.41, 0.29))
    for x in (-4.4, -1.5, 1.5, 4.4):
        for y in (-5.0, -3.2, 0, 3.2):
            b.cyl((x, y, 1.1), .16, 2.2, wd, segs=8)
    for x in (-4.4, 1.5):                                 # crossed braces under the house
        b.line((x, -5.0, .3), (x + 2.9, -5.0, 2.0), .07, wd)
        b.line((x + 2.9, -5.0, .3), (x, -5.0, 2.0), .07, wd)
    for y in (-5.0, -1.6):
        b.line((-4.4, y, .3), (-4.4, y + 3.2, 2.0), .07, wd)
    n = 26
    for i in range(n):                                    # a gallery along the front
        b.box((-4.9 + (i + .5) * 9.8 / n, -4.35, 2.24), (9.8 / n - .04, 1.95, .12), dk)
    for x in (-4.8, -2.95, .4, 2.6, 4.8):
        b.cyl((x, -5.25, 2.8), .06, 1.1, wd, segs=6)
    for x0, x1 in ((-4.8, -2.95), (.4, 4.8)):
        for z in (2.85, 3.3):
            b.line((x0, -5.25, z), (x1, -5.25, z), .045, wd)
    for z in (2.85, 3.3):
        b.line((-4.8, -5.25, z), (-4.8, -3.5, z), .045, wd)
    for i in range(8):                                    # the stair, straight down to the ground
        b.box((-1.25, -5.5 - i * .3, 2.1 - i * .28), (1.7, .34, .1), dk)
    for x in (-2.1, -.4):
        b.line((x, -5.3, 2.2), (x, -7.75, -.05), .08, wd)
        b.line((x, -5.25, 3.3), (x, -7.6, 1.05), .045, wd)
        b.cyl((x, -7.6, .5), .06, 1.1, wd, segs=6)
    return 5.9, 5.5


def k_court(b):
    for i, c in enumerate((T.ALLOY2, T.OCHRE, T.ALLOY)):
        _box(b, COURT["wings"][i], c, 81 + i)
    b.box((0, -1.6, .03), (6.6, 5.4, .06), b.m("yard", (0.55, 0.47, 0.38)))
    return 4.8, 8.0


def k_barn(b):
    s = BARN["wings"][0]
    _box(b, s, T.ALLOY2, 85)
    b.box((-2.0, -4.56, 2.1), (4.4, .1, 4.2), b.m("bigdoor", (0.36, 0.30, 0.25)))
    for x in (-4.2, -3.1, -2.0, -0.9, 0.2):
        b.box((x, -4.64, 2.1), (.12, .08, 4.2), b.m("doorrib", (0.25, 0.21, 0.18)))
    return 6.6, 6.5


def k_gate(b):
    w = GATE["wings"]
    _box(b, w[0], T.ALLOY2, 86)
    _box(b, w[1], T.ALLOY2, 87)
    _box(b, w[2], T.OCHRE, 88, w[2]["z0"])
    wd = b.m("post", (0.40, 0.31, 0.22))
    for y in (-1.9, -.6, .7, 1.9):
        b.box((0, y, 3.8), (4.6, .24, .26), wd)
    for x in (-1, 1):
        b.line((x * 2.2, -1.9, 2.7), (x * 1.1, -1.9, 3.75), .1, wd)
    return 7.6, 4.5


def k_hut(b):
    _box(b, HUT["wings"][0], T.OCHRE, 89)
    return 3.3, 2.4


def k_round(b):
    r, h = ROUND["round"], ROUND["h"]
    b.cyl((0, 0, .15), r + .15, .3, b.m("plinth", (0.30, 0.29, 0.27)), segs=40)
    b.cyl((0, 0, h / 2), r, h, b.m("wallr", T.DIRT, grad=(T.ALLOY2, 1.6)), segs=40)
    b.cyl((0, 0, h + .12), r + .2, .24, b.m("roof", T.GRAPHITE), segs=40)
    seam = b.m("seamr", tuple(x * .78 for x in T.ALLOY2))
    for i in range(20):
        a = i / 20 * math.tau
        b.box((math.cos(a) * r, math.sin(a) * r, h / 2), (.05, .06, h - .1), seam, rot=a)
    T.door(b, 0, -r + .02, w=1.2)
    for d in ROUND["win"]:
        a = math.radians(d)
        b.box((math.cos(a) * r, math.sin(a) * r, 1.65), (.1, 1.36, 1.1), b.m("wframe", T.GRAPHITE), rot=a)
        b.box((math.cos(a) * (r + .05), math.sin(a) * (r + .05), 1.65), (.08, 1.2, .94), b.m("glass", T.GLASS), glow=True, rot=a)
    T.vent(b, 1.6, 1.8, h + .2)
    return h + .9, 4.6


SHAPE = {"bld_ell": ELL, "bld_tower": TOWER, "bld_long": LONG, "bld_step": STEP, "bld_stilt": STILT, "bld_round": ROUND,
         "bld_court": COURT, "bld_barn": BARN, "bld_gate": GATE, "bld_hut": HUT}
T.KINDS.update({
    "bld_ell": (k_ell, ["building"], 14, 14), "bld_tower": (k_tower_house, ["building", "landmark"], 6.4, 6.4), "bld_long": (k_long, ["building"], 20, 7),
    "bld_step": (k_step, ["building"], 13, 10), "bld_stilt": (k_stilt, ["building"], 9.6, 10.4), "bld_round": (k_round, ["building"], 9.4, 9.4),
    "bld_court": (k_court, ["building"], 16, 13), "bld_barn": (k_barn, ["building"], 14, 9), "bld_gate": (k_gate, ["building", "landmark"], 12.8, 5.2),
    "bld_hut": (k_hut, ["building"], 4.4, 3.6),
})
