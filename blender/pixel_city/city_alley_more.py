"""More for the back alleys (Grigor 12-31: "I want more variety to back alleys with more things that make sense for back alleys").
Adds to city_alley's sets: what leans on a wall (LEANS2), what hangs over a lane or closes its mouth (OVER), what stands free in it
(FREE), and three more kinds of path (PAVES). city_alley.THINGS and GROUNDS hold them all; alley_kit.gd knows them by the same names.
"""
import math
import random

import city_alley as A
import city_parts as P

LEN, WIDE, OUT = A.LEN, A.WIDE, A.OUT
TAU = 2 * math.pi
WIRE = (0.12, 0.11, 0.12)
GLOW = (1.0, 0.70, 0.38)


def ckey(n, c):
    return "%s%d" % (n, int(sum(c) * 90))


def litter(F, r, n, a, e, o0=.8, o1=1.2):
    for i in range(n):
        c = r.choice([P.PALE, P.TIN, P.RUST, P.CLOTHS[0], P.CLOTHS[1]])
        F.box(ckey("lit", c), c, r.uniform(a, e), r.uniform(o0, o1), .1, (r.uniform(.07, .22), r.uniform(.05, .16), .04))


def bulb(F, t, o, z, up=.5, c=GLOW, s=.17):
    F.k.rod("wire0", WIRE, F.at(t, o, z + up), F.at(t, o, z), .012, .012, 4)
    F.k.rod("fr", P.IRON, F.at(t, o, z + .16), F.at(t, o, z + .05), .03, .13, 10)
    F.blob("glow_ln" if c == GLOW else "glow_r", c, t, o, z, (s, s, s * 1.2), 1, .02, 8)


def wet(F, r, n, a, e, o0=.6, o1=1.1, c=(0.27, 0.32, 0.34)):
    for i in range(n):
        F.cyl(ckey("pud", c), c, r.uniform(a, e), r.uniform(o0, o1), .085 + i * .0002, r.uniform(.12, .3), .003, 12)


# ------------------------------------------------------------------ on a wall
def stair(F, r):
    """an iron stair to a door on the first floor, everything stored under it"""
    n, x0, x1, top = 13, -1.6, .75, 3.0
    for i in range(n):
        q = (i + .5) / n
        F.box("tread", P.tone(P.IRON, 1.25 + .2 * (i % 2)), x0 + (x1 - x0) * q, .56, top * (i + 1) / n, (.24, .84, .05))
    for o in (.14, .98):
        F.k.rod("fr", P.IRON, F.at(x0 - .05, o, .05), F.at(x1, o, top), .055, .055, 5)
        F.k.rod("rail", P.RUST, F.at(x0, o, 1.0), F.at(x1, o, top + .95), .03, .03, 5)
        for i in range(5):
            q = i / 4
            F.k.rod("rail", P.RUST, F.at(x0 + (x1 - x0) * q, o, top * q + .05), F.at(x0 + (x1 - x0) * q, o, top * q + 1.0), .022, .022, 4)
    F.box("tread", P.tone(P.IRON, 1.35), 1.22, .56, top, (1.0, .96, .07))
    for t in (.78, 1.68):
        F.k.rod("fr", P.IRON, F.at(t, .98, 0), F.at(t, .98, top + .95), .04, .04, 5)
    F.k.rod("fr", P.IRON, F.at(1.68, .12, 0), F.at(1.68, .12, top + .95), .04, .04, 5)
    for z in (.5, .95):
        F.k.rod("rail", P.RUST, F.at(.78, .98, top + z), F.at(1.68, .98, top + z), .028, .028, 5); F.k.rod("rail", P.RUST, F.at(1.68, .12, top + z), F.at(1.68, .98, top + z), .028, .028, 5)
    P.door(F, r, 1.2, top + .02, .85, 2.0, (0.24, 0.38, 0.38), .05, True)
    P.plant(F.k, r, *F.at(1.5, .82, top + .04), .16)
    F.box(ckey("cl", P.CLOTHS[0]), P.CLOTHS[0], 1.2, 1.01, top + .62, (.5, .04, .62))
    P.crate(F.k, r, *F.at(.35, .5, 0)[:2], 0, .6, .5); P.crate(F.k, r, *F.at(.4, .52, 0)[:2], .5, .5, .4)
    F.k.rod("tyre", (0.14, 0.13, 0.14), F.at(1.25, .35, .3), F.at(1.25, .5, .32), .33, .33, 16); F.k.rod("dark", P.DARK, F.at(1.25, .33, .3), F.at(1.25, .52, .32), .17, .17, 10)
    P.sacks(F.k, r, *F.at(-.2, .55, 0)[:2], 3, 0, .2)


def shrine(F, r):
    """a small god of the lane: a niche with a tiled roof, candles, oranges, a string of flowers"""
    F.box("mort", P.tone(P.PALE, .75), 0, .3, .45, (1.1, .6, .9)); F.box("cope", P.tone(P.PALE, .95), 0, .33, .93, (1.3, .74, .08))
    for i in range(7):
        c = P.tone((0.24, 0.42, 0.44), r.uniform(.8, 1.2))
        F.box("til%d" % (i % 3), c, -.48 + i * .16, .615, .62, (.14, .03, .3), 0, 0)
    F.box("red", (0.55, 0.17, 0.13), 0, .16, 1.42, (.92, .24, .92)); F.box("dark", P.DARK, 0, .29, 1.4, (.66, .05, .68))
    for q in (-.42, .42):
        F.box("red", (0.55, 0.17, 0.13), q, .4, 1.42, (.09, .09, .92))
    F.blob("gold", (0.78, 0.58, 0.24), 0, .36, 1.3, (.26, .2, .42), 1, .02, 10); F.blob("gold", (0.78, 0.58, 0.24), 0, .36, 1.58, (.17, .16, .19), 1, .02, 10)
    for q in (-1, 1):
        for i in range(5):
            F.box("til%d" % (i % 2), P.tone((0.27, 0.38, 0.36), (.85, 1.1)[i % 2]), q * (.1 + i * .13), .34, 2.12 - i * .055, (.14, .78, .05), 0, q * .4)
    F.k.rod("til0", (0.25, 0.36, 0.34), F.at(0, 0, 2.18), F.at(0, .76, 2.18), .05, .05, 6)
    for i in range(7):
        t, o = -.5 + i * .165, .52 + .1 * (i % 2)
        h = r.uniform(.08, .2)
        F.k.rod("wax", (0.80, 0.72, 0.58), F.at(t, o, .97), F.at(t, o, .97 + h), .03, .03, 7); F.blob("glow_ln", GLOW, t, o, 1.01 + h, (.05, .05, .1), 1, .02, 6)
    for i in range(5):
        F.blob("org", (0.80, 0.44, 0.16), -.16 + (i % 3) * .12, .5 + (i // 3) * .1, 1.03 + (i // 3) * .06, (.12, .12, .12), i, .04, 7)
    for i in range(17):
        q = i / 16
        F.blob("fl%d" % (i % 2), ((0.82, 0.54, 0.18), (0.74, 0.28, 0.24))[i % 2], -.52 + 1.04 * q, .52, 1.95 - .26 * math.sin(q * math.pi), (.1, .09, .1), i, .15, 6)
    F.cyl("ash", (0.40, 0.33, 0.28), .75, .5, 0, .15, .3, 12)
    for i in range(5):
        F.k.rod("inc", (0.62, 0.32, 0.22), F.at(.75, .5, .3), F.at(.7 + i * .03, .46 + .02 * (i % 2), .62), .01, .008, 4)
    P.plant(F.k, r, *F.at(-.78, .4, 0), .2, 0); F.box("mat2", (0.52, 0.30, 0.22), 0, 1.0, .09, (.8, .4, .05))


def cards(F, r):
    """the game that has been going on since last week"""
    F.k.rod("tb", P.WOOD, F.at(0, .75, 0), F.at(0, .75, .6), .05, .05, 6); F.k.rod("spool", P.tone(P.WOOD, .9), F.at(0, .75, .6), F.at(0, .75, .67), .56, .56, 20); F.cyl("felt", (0.20, 0.36, 0.28), 0, .75, .67, .48, .012, 20)
    for i in range(9):
        a = r.uniform(0, TAU)
        F.box(("cd0", "cd1")[i % 2], ((0.82, 0.78, 0.68), (0.66, 0.22, 0.18))[i % 2], math.cos(a) * r.uniform(.1, .38), .75 + math.sin(a) * r.uniform(.1, .38), .69 + i * .001, (.09, .13, .008), 0, 0)
    for i in range(6):
        F.cyl("chip%d" % (i % 2), ((0.76, 0.60, 0.26), (0.30, 0.42, 0.48))[i % 2], -.05 + .07 * (i % 3), .72 + .07 * (i // 3), .685, .03, .02 + .02 * (i % 3), 8)
    for a in (.3, 2.0, 3.5, 5.1):
        t, o = math.cos(a) * .92, .75 + math.sin(a) * .58
        c = r.choice([P.CLOTHS[1], P.CLOTHS[2], (0.24, 0.36, 0.36), P.WOOD])
        F.cyl(ckey("st", c), c, t, max(.24, o), 0, .17, .42, 10); F.cyl(ckey("sts", c), P.tone(c, 1.25), t, max(.24, o), .42, .19, .05, 10)
    for i, (t, o) in enumerate(((.26, .95), (-.3, .52), (1.25, .3), (1.33, .42), (1.18, .45))):
        z = .68 if i < 2 else 0
        c = [(0.26, 0.38, 0.26), (0.40, 0.26, 0.14)][i % 2]
        F.k.rod("btl%d" % (i % 2), c, F.at(t, o, z), F.at(t, o, z + .2), .04, .04, 7); F.k.rod("btl%d" % (i % 2), c, F.at(t, o, z + .2), F.at(t, o, z + .3), .035, .015, 7)
    P.tin(F, r, -.1, 2.2, 2.9, .06, .1); bulb(F, 0, .72, 1.75, .5)
    F.k.rod("fr", P.IRON, F.at(0, .02, 2.45), F.at(0, .72, 2.25), .025, .025, 5)
    F.box("brd", (0.14, 0.17, 0.16), -.95, .12, 1.5, (.7, .05, .9), 0, .03)
    for i in range(14):
        F.box("chk", (0.72, 0.70, 0.62), -1.2 + (i % 4) * .15, .15, 1.8 - (i // 4) * .17, (.09, .01, .03), 0, r.uniform(-.3, .3))
    P.posters(F, r, .95, 1.55, 3, .6); litter(F, r, 12, -1.3, 1.3, .3, 1.25)


def mend(F, r):
    """a mender who works where the light is: a bench, a board of tools, a scooter with its insides out"""
    F.box("plank2", P.WOOD, -.7, .4, .82, (1.7, .7, .08))
    for q in (-1.45, .05):
        F.box("plank0", P.tone(P.WOOD, .75), q, .4, .4, (.1, .6, .8))
    F.box("plank0", P.tone(P.WOOD, .7), -.7, .4, .28, (1.5, .6, .05)); P.crate(F.k, r, *F.at(-1.1, .4, 0)[:2], .3, .4, .3); F.box("bx_g", (0.26, 0.40, 0.38), -.45, .42, .42, (.5, .36, .24))
    F.box("pegb", (0.44, 0.33, 0.24), -.7, .07, 1.55, (1.7, .04, .95))
    for i in range(11):
        t, z = -1.42 + (i % 6) * .28, 1.78 - (i // 6) * .42
        c = r.choice([P.TIN, P.IRON, P.RUST, (0.60, 0.24, 0.18)])
        h = r.uniform(.16, .34)
        F.k.rod(ckey("tl", c), c, F.at(t, .11, z), F.at(t + r.uniform(-.03, .03), .11, z - h), .022, .018, 5); F.box(ckey("tl", c), c, t, .11, z, (r.uniform(.06, .13), .04, .06))
    F.box("vise", (0.24, 0.32, 0.38), -.15, .6, .95, (.2, .3, .16)); F.k.rod("tl9", P.TIN, F.at(-.15, .74, .95), F.at(-.15, .95, .95), .02, .02, 5)
    F.cyl("oilc", (0.62, 0.30, 0.18), -1.3, .35, .86, .07, .2, 9); F.blob("rag", P.CLOTHS[0], -.75, .5, .9, (.3, .2, .08), 3, .4, 8); F.k.rod("eng", P.tone(P.TIN, .7), F.at(-1.0, .5, .86), F.at(-1.0, .5, 1.06), .13, .1, 9)
    c = (0.62, 0.40, 0.18)                             # the scooter, one wheel off, on a crate
    P.crate(F.k, r, *F.at(.95, .5, 0)[:2], 0, .5, .32, .1)
    F.k.rod("tyre", (0.14, 0.13, 0.14), F.at(.45, .46, .4), F.at(.45, .56, .4), .27, .27, 16); F.k.rod("tin_p", P.TIN, F.at(.45, .45, .4), F.at(.45, .57, .4), .1, .1, 9)
    F.box("sc", c, 1.0, .5, .42, (.6, .34, .08)); F.blob("sc", c, .55, .5, .72, (.7, .38, .36), 2, .05, 12); F.box("sc2", P.tone(c, .8), 1.36, .5, .82, (.1, .4, .72), 0, -.2); F.k.rod("fr", P.IRON, F.at(1.42, .5, .45), F.at(1.3, .5, 1.2), .035, .035, 6); F.k.rod("fr", P.IRON, F.at(1.3, .2, 1.2), F.at(1.3, .8, 1.2), .03, .03, 6)
    F.cyl("tyre", (0.14, 0.13, 0.14), 1.4, 1.0, .02, .27, .1, 16); F.cyl("tin_p", P.TIN, 1.4, 1.0, .1, .1, .03, 9)
    for i in range(16):
        q = r.choice([P.TIN, P.IRON, P.RUST])
        F.box(ckey("bit", q), q, r.uniform(-.4, 1.2), r.uniform(.85, 1.2), .1, (r.uniform(.05, .16),) * 2 + (.05,))
    wet(F, r, 5, .2, 1.1, .8, 1.1, (0.13, 0.12, 0.13)); bulb(F, -.7, .5, 1.95, .3); F.k.rod("fr", P.IRON, F.at(-.7, .02, 2.3), F.at(-.7, .5, 2.25), .025, .025, 5)


def wash(F, r):
    """the lane's washing place: a stone trough, a tap that never quite shuts, tubs, a board, soap water running off"""
    for t, o, w, d in ((-.35, .12, 2.0, .16), (-.35, .82, 2.0, .16), (-1.27, .47, .16, .86), (.57, .47, .16, .86)):
        F.box("stn", (0.52, 0.48, 0.43), t, o, .38, (w, d, .76)); F.box("cope", (0.62, 0.57, 0.50), t, o, .78, (w + .04, d + .05, .06))
    F.box("wat", (0.36, 0.48, 0.50), -.35, .47, .62, (1.75, .6, .02))
    for i in range(12):
        F.blob("foam", (0.82, 0.84, 0.82), r.uniform(-1.1, .3), r.uniform(.25, .7), .65, (r.uniform(.1, .28), r.uniform(.1, .2), .06), i, .3, 7)
    F.k.rod("pipe2", P.tone(P.TIN, .8), F.at(-.35, .08, .8), F.at(-.35, .08, 1.35), .035, .035, 7); F.k.rod("brs", (0.70, 0.52, 0.26), F.at(-.35, .08, 1.25), F.at(-.35, .32, 1.22), .035, .03, 7); F.k.rod("brs", (0.70, 0.52, 0.26), F.at(-.35, .32, 1.24), F.at(-.35, .33, 1.12), .03, .025, 7)
    F.k.rod("drp", (0.70, 0.80, 0.82), F.at(-.35, .33, 1.1), F.at(-.35, .33, .64), .012, .012, 4)
    F.box("wbd", P.WOOD, .05, .62, .85, (.42, .05, .7), .3)
    for i in range(6):
        F.box("wbt", P.TIN, .05, .6 + i * .012, .7 + i * .07, (.34, .05, .03), .3)
    for t, o, c, rr in ((1.05, .5, (0.30, 0.42, 0.48), .34), (1.25, 1.05, (0.60, 0.58, 0.52), .24)):
        F.k.rod(ckey("tub", c), c, F.at(t, o, .02), F.at(t, o, .36), rr * .82, rr, 16); F.cyl("wat" if rr > .3 else "foam", (0.36, 0.48, 0.50) if rr > .3 else (0.82, 0.84, 0.82), t, o, .33, rr * .9, .02, 16)
    for i in range(5):
        q = P.CLOTHS[i % len(P.CLOTHS)]
        F.blob(ckey("rag", q), q, 1.05 + r.uniform(-.14, .14), .5 + r.uniform(-.14, .14), .4, (.24, .2, .14), i, .4, 8)
    F.k.rod("plank0", P.WOOD, F.at(-1.35, .1, 1.75), F.at(1.35, .1, 1.75), .02, .02, 5)
    for i, t in enumerate((-1.1, -.75, .35, .8, 1.15)):
        q = r.choice(P.CLOTHS + [(0.74, 0.70, 0.62)])
        P.L.cloth(F.k, ckey("cl_h", q), q, F.at(t - .15, .12, 1.76), F.at(t + .15, .12, 1.76), F.at(t + .16, .2, 1.2), F.at(t - .14, .2, 1.24), sag=.03, seed=i)
    wet(F, r, 14, -1.3, 1.3, .9, 1.25); F.blob("soap", (0.76, 0.66, 0.40), .57, .3, .84, (.14, .09, .06), 1, .1, 7)


def door(F, r):
    """a kitchen's back door: the light left on, the fan that never stops, peelings, a stool for one cigarette"""
    P.door(F, r, -.35, 0, .95, 2.05, (0.46, 0.28, 0.18), .16, False)
    F.box("glow_win", (0.90, 0.62, 0.34), -.35, .262, 1.75, (.46, .02, .42)); F.box("fr", P.IRON, -.35, .27, 1.75, (.04, .02, .42))
    for i in range(5):
        F.box("can%d" % (i % 2), P.tone((0.30, 0.42, 0.42), (.82, 1.05)[i % 2]), -.83 + i * .24, .5, 2.62, (.24, .95, .04), .22)
    for q in (-.88, .18):
        F.k.rod("fr", P.IRON, F.at(q, .06, 2.3), F.at(q, .85, 2.55), .022, .022, 4)
    bulb(F, .42, .35, 2.1, .2); F.k.rod("fr", P.IRON, F.at(.42, .04, 2.32), F.at(.42, .35, 2.3), .02, .02, 4)
    F.box("duct", P.tone(P.TIN, .82), .95, .26, 2.35, (.62, .5, .62)); F.k.rod("dark", P.DARK, F.at(.95, .5, 2.35), F.at(.95, .525, 2.35), .23, .23, 16)
    for i in range(5):
        F.k.rod("ribs", P.tone(P.TIN, .6), F.at(.95, .53, 2.35), F.at(.95 + math.cos(i * TAU / 5) * .22, .53, 2.35 + math.sin(i * TAU / 5) * .22), .03, .02, 4)
    F.k.rod("duct", P.tone(P.TIN, .75), F.at(.95, .2, 2.66), F.at(.95, .2, 3.3), .14, .14, 10); P.soot(F, .95, 2.0, .6, 1.1)
    for i, (t, o) in enumerate(((.75, .45), (1.12, .4), (.95, .8))):
        c = [(0.60, 0.58, 0.52), (0.30, 0.42, 0.48), (0.58, 0.30, 0.20)][i]
        F.k.rod(ckey("bk", c), c, F.at(t, o, .01), F.at(t, o, .32), .13, .16, 12)
        for j in range(6):
            q = [(0.52, 0.56, 0.26), (0.72, 0.60, 0.36), (0.66, 0.34, 0.20)][(i + j) % 3]
            F.blob(ckey("pl", q), q, t + r.uniform(-.09, .09), o + r.uniform(-.09, .09), .34, (.11, .09, .06), j, .4, 5)
    F.cyl("stool", (0.24, 0.36, 0.36), -1.15, .5, 0, .17, .44, 10); F.cyl("tin_k", P.RUST, -1.15, .5, .44, .07, .08, 8)
    P.sacks(F.k, r, *F.at(1.2, .2, 0)[:2], 2, 0, .1); P.posters(F, r, -1.1, 1.6, 2, .3); litter(F, r, 10, -1.1, 1.2, .8, 1.1)


def den(F, r):
    """a door that doesn't say what it is: steel, a slot at eye height, a red lamp, somebody's chair"""
    c = (0.26, 0.27, 0.30)
    F.box("lintel", (0.20, 0.19, 0.20), 0, .1, 1.2, (1.4, .2, 2.44)); F.box("std", c, 0, .2, 1.14, (1.05, .1, 2.2))
    for i in range(4):
        for j in range(7):
            if i in (0, 3) or j in (0, 6):
                F.blob("rvt", P.tone(c, 1.5), -.44 + i * .293, .255, .14 + j * .335, (.05, .03, .05), 1, .01, 6)
    F.box("dark", P.DARK, 0, .255, 1.66, (.36, .02, .1)); F.box("glow_r", (1.0, .30, .20), .06, .262, 1.66, (.14, .01, .05)); F.box("std2", P.tone(c, .7), 0, .26, 1.2, (.8, .02, .06)); F.k.rod("fr", P.TIN, F.at(.38, .32, .95), F.at(.38, .32, 1.25), .02, .02, 5)
    F.box("fr", P.IRON, 0, .3, 2.62, (.2, .3, .08)); F.blob("glow_r", (1.0, .30, .20), 0, .36, 2.52, (.17, .17, .2), 1, .02, 8)
    F.box("cam", (0.62, 0.60, 0.55), .85, .32, 2.5, (.14, .34, .14), .2); F.box("dark", P.DARK, .85, .5, 2.47, (.09, .03, .09), .2); F.k.rod("wire0", WIRE, F.at(.85, .1, 2.5), F.at(.85, .08, 3.0), .015, .015, 4)
    F.box("chr", P.CLOTHS[2], -.95, .42, .44, (.46, .44, .07)); F.box("chr", P.CLOTHS[2], -.95, .22, .78, (.46, .06, .6), -.1)
    for q in (-1.14, -.76):
        for o in (.24, .6):
            F.k.rod("fr", P.IRON, F.at(q, o, 0), F.at(q, o, .42), .02, .02, 4)
    F.box("bk", P.CLOTHS[0], -.95, .45, .49, (.2, .26, .04)); F.box("stp", P.tone(P.PALE, .55), 0, .5, .06, (1.3, .6, .12)); F.cyl("ash", (0.40, 0.33, 0.28), .8, .4, 0, .12, .5, 10)
    for i in range(4):
        q = P.CLOTHS[(i * 3) % len(P.CLOTHS)]
        F.box(ckey("tag", q), q, .95 + r.uniform(-.2, .2), .1, .9 + i * .28, (r.uniform(.2, .5), .015, r.uniform(.06, .2)), 0, r.uniform(-.5, .5))


def paint(F, r):
    """a wall somebody painted at night, over what somebody painted before"""
    F.box("und", (0.30, 0.42, 0.44), 0, .085, 1.35, (2.9, .02, 2.2)); F.box("und2", (0.24, 0.34, 0.38), -.5, .097, .75, (1.8, .012, .95), 0, .05)
    def disc(key, c, t, z, s, o):
        F.k.rod(key, c, F.at(t, o, z), F.at(t, o + .008, z), s, s, 26)
    disc("sunr", (0.72, 0.30, 0.20), .45, 1.55, .78, .105); disc("suno", (0.82, 0.52, 0.24), .45, 1.55, .6, .114); disc("suny", (0.86, 0.70, 0.40), .45, 1.55, .4, .123)
    for w, (u0, v0, u1, v1, u2, v2) in enumerate(((-.95, 1.95, -.2, 2.35, .3, 1.45), (.3, 1.45, .75, 2.5, 1.35, 2.2), (.3, 1.5, .25, 1.15, -.15, .85))):   # a heron over the sun
        for i in range(16):
            q = i / 15
            t, z = (1 - q) ** 2 * u0 + 2 * q * (1 - q) * u1 + q * q * u2, (1 - q) ** 2 * v0 + 2 * q * (1 - q) * v1 + q * q * v2
            g = .1 + .26 * math.sin(math.pi * (q if w == 2 else (q if w == 0 else 1 - q)) ** 1.4)
            F.box("brd1", (0.13, 0.14, 0.20), t, .135, z - g * .3, (.11, .012, g))
    for i in range(6):
        F.box("brd1", (0.13, 0.14, 0.20), .34 + i * .07, .137, 1.47 + .05 * i, (.09, .012, .1)); F.box("brd2", (0.80, 0.74, 0.62), .76 + i * .05, .14, 1.76 + .012 * i, (.06, .01, .05 - i * .006))
    for i in range(22):
        c = r.choice([(0.80, 0.52, 0.22), (0.70, 0.26, 0.22), (0.78, 0.72, 0.60), (0.26, 0.48, 0.48), (0.46, 0.26, 0.40)])
        F.box(ckey("tag", c), c, r.uniform(-1.35, 1.35), .13 + i * .0008, r.uniform(.3, 1.1), (r.uniform(.12, .5), .012, r.uniform(.04, .16)), 0, r.uniform(-.7, .7))
    for i in range(12):                                # it ran
        c = r.choice([(0.72, 0.30, 0.20), (0.82, 0.52, 0.24), (0.13, 0.14, 0.20)])
        h = r.uniform(.2, .7)
        F.box(ckey("tag", c), c, r.uniform(-.3, 1.1), .14, 1.0 - h / 2, (.025, .01, h))
    P.posters(F, r, -1.0, 1.7, 7, .8)
    for i in range(6):                                 # the cans
        c = [(0.72, 0.30, 0.20), (0.82, 0.52, 0.24), (0.26, 0.48, 0.48)][i % 3]
        t, o = r.uniform(-.2, 1.2), r.uniform(.25, .5)
        if i % 2:
            F.k.rod(ckey("can", c), c, F.at(t, o, .06), F.at(t + .18, o + .04, .06), .04, .04, 8)
        else:
            F.k.rod(ckey("can", c), c, F.at(t, o, 0), F.at(t, o, .2), .04, .04, 8); F.k.rod("wax", (0.80, 0.76, 0.68), F.at(t, o, .2), F.at(t, o, .24), .02, .02, 6)


def pipes(F, r):
    """the steam that heats the quarter, in pipes nobody has the plans of"""
    for z, rr, c, o in ((.42, .19, P.RUST, .3), (.88, .13, (0.52, 0.50, 0.46), .24), (1.2, .08, (0.34, 0.37, 0.37), .2)):
        F.k.rod(ckey("pp", c), c, F.at(-1.65, o, z), F.at(1.65, o, z), rr, rr, 14)
        for t in (-1.3, -.35, .75, 1.45):
            F.k.rod("flg", P.tone(c, .65), F.at(t - .045, o, z), F.at(t + .045, o, z), rr * 1.32, rr * 1.32, 14)
    for t in (-.85, .3, 1.15):
        F.box("fr", P.IRON, t, .24, .62, (.08, .42, 1.3))
    F.k.rod(ckey("pp", P.RUST), P.RUST, F.at(-.05, .3, .42), F.at(-.05, .3, 1.9), .11, .11, 12); F.k.rod(ckey("pp", P.RUST), P.RUST, F.at(-.05, .3, 1.9), F.at(-.05, .02, 2.05), .11, .11, 12)
    for a in range(12):                                # the wheel
        x = lambda i: F.at(-.05 + math.cos(i * TAU / 12) * .24, .52, 1.42 + math.sin(i * TAU / 12) * .24)
        F.k.rod("whl", (0.62, 0.18, 0.14), x(a), x(a + 1), .028, .028, 5)
        if a % 3 == 0:
            F.k.rod("whl", (0.62, 0.18, 0.14), F.at(-.05, .52, 1.42), x(a), .02, .02, 4)
    F.k.rod("fr", P.IRON, F.at(-.05, .3, 1.42), F.at(-.05, .54, 1.42), .035, .035, 6)
    F.k.rod("gau", (0.78, 0.74, 0.64), F.at(.75, .36, 1.42), F.at(.75, .4, 1.42), .12, .12, 14); F.box("tag9", (0.60, 0.16, 0.12), .77, .41, 1.44, (.02, .01, .1), 0, .6); F.k.rod("brs", (0.70, 0.52, 0.26), F.at(.75, .24, .95), F.at(.75, .36, 1.34), .02, .02, 5)
    F.blob("lag", (0.68, 0.62, 0.50), -.7, .3, .43, (.62, .46, .46), 3, .1, 12)       # where it leaks, wrapped in what there was
    for i in range(4):
        F.k.rod("rag8", P.CLOTHS[i % 3], F.at(-.92 + i * .14, .3, .43), F.at(-.88 + i * .14, .3, .43), .235, .235, 12)
    wet(F, r, 9, -1.2, 0, .5, .8); P.tin(F, r, 1.2, 1.75, .5, .4, .12, (0.60, 0.46, 0.20)); litter(F, r, 6, -1.4, 1.4, .5, .75)


def scrap(F, r):
    """what nobody could carry further: washing machines, a fridge, dead screens, a bed's springs"""
    c = (0.68, 0.66, 0.60)
    F.box("wm", c, -1.0, .36, .44, (.62, .62, .86)); F.k.rod("dark", P.DARK, F.at(-1.0, .67, .42), F.at(-1.0, .69, .42), .2, .2, 16); F.k.rod("wmr", P.TIN, F.at(-1.0, .665, .42), F.at(-1.0, .685, .42), .24, .24, 16); F.box("wm2", P.tone(c, .7), -1.0, .675, .78, (.52, .02, .1))
    F.box("wmb", (0.40, 0.50, 0.50), -.98, .34, 1.2, (.58, .56, .6), 0, .08); F.box("dark", P.DARK, -.98, .625, 1.2, (.42, .03, .42), 0, .08)
    F.box("frd", (0.50, 0.58, 0.54), -.22, .34, .85, (.66, .6, 1.66), .02, -.06); F.box("dark", P.DARK, -.2, .65, .62, (.52, .02, .98), .02, -.06); F.box("frd2", (0.56, 0.64, 0.60), .28, .82, .62, (.1, .62, 1.0), 0, .1)
    for i in range(3):
        F.box("fr", P.TIN, -.2, .66, .35 + i * .3, (.5, .03, .02), 0, -.06)
    for i, (t, o, z, s) in enumerate(((.68, .3, .22, .52), (.72, .3, .62, .44), (1.15, .5, .2, .46), (1.2, .85, .16, .36))):
        q = P.tone((0.34, 0.32, 0.30), r.uniform(.8, 1.3))
        F.box("scr%d" % (i % 2), q, t, o, z, (s, .34, s * .8), .05, r.uniform(-.12, .12)); F.box("scg%d" % (i % 2), ((0.20, 0.30, 0.32), (0.28, 0.36, 0.34))[i % 2], t, o + .18, z + .01, (s * .8, .02, s * .58), .05, 0)
    for i in range(7):                                 # the springs against the wall
        for j in range(5):
            F.k.rod("spr", P.RUST, F.at(.5 + i * .15, .12 + j * .01, 1.0 + j * .2), F.at(.5 + i * .15, .13 + j * .01, 1.12 + j * .2), .05, .05, 6)
    for z in (.95, 1.95):
        F.k.rod("fr", P.IRON, F.at(.42, .12, z), F.at(1.48, .12, z), .025, .025, 5)
    F.k.rod("fr", P.IRON, F.at(.42, .12, .95), F.at(.42, .12, 1.95), .025, .025, 5); F.k.rod("fr", P.IRON, F.at(1.48, .12, .95), F.at(1.48, .12, 1.95), .025, .025, 5)
    for i in range(9):
        a, b = r.uniform(-1.2, 1.3), r.uniform(.75, 1.2)
        q = [WIRE, (0.34, 0.16, 0.12), (0.20, 0.24, 0.25)][i % 3]
        F.k.wire(F.at(a, b, .14), F.at(a + r.uniform(-.5, .5), b + r.uniform(-.2, .2), .12), -.05, .018, "wire%d" % (i % 3), q, 6)
    litter(F, r, 16, -1.4, 1.4, .75, 1.2)


def coop(F, r):
    """hens on the back wall, two storeys of them, and the one that got out"""
    for z in (.32, 1.02):
        F.box("dark", P.DARK, 0, .42, z + .3, (2.1, .66, .56)); F.box("plank%d" % int(z), P.WOOD, 0, .42, z, (2.24, .78, .06))
        for i in range(15):
            F.k.rod("wire0", P.tone(P.TIN, .8), F.at(-1.05 + i * .15, .77, z), F.at(-1.05 + i * .15, .77, z + .6), .009, .009, 4)
        for i in range(3):
            F.k.rod("wire0", P.tone(P.TIN, .8), F.at(-1.05, .77, z + .15 + i * .15), F.at(1.05, .77, z + .15 + i * .15), .009, .009, 4)
    for q in (-1.08, 0, 1.08):
        for o in (.08, .78):
            F.box("plank0", P.tone(P.WOOD, .8), q, o, .84, (.08, .08, 1.66))
    for i in range(5):
        P_c = [P.TIN, P.RUST][i % 2]
        F.box(ckey("tin", P_c), P_c, -.96 + i * .48, .3, 1.78, (.5, .62, .04), .12)

    def hen(t, o, z, c, s=1.0, look=1):
        F.blob(ckey("hn", c), c, t, o, z + .16 * s, (.32 * s, .22 * s, .24 * s), 2, .06, 9); F.blob(ckey("hn", c), c, t + look * .15 * s, o, z + .32 * s, (.12 * s, .11 * s, .15 * s), 1, .03, 8); F.blob("cmb", (0.78, 0.20, 0.14), t + look * .15 * s, o, z + .42 * s, (.08 * s, .03, .07 * s), 1, .1, 5); F.blob(ckey("hn", c), P.tone(c, .8), t - look * .18 * s, o, z + .26 * s, (.12 * s, .08 * s, .2 * s), 1, .2, 6)
    for i, (t, z) in enumerate(((-.7, .36), (.5, .36), (-.3, 1.06), (.75, 1.06))):
        hen(t, .6, z, [(0.74, 0.62, 0.48), (0.52, 0.28, 0.17), (0.78, 0.74, 0.66), (0.42, 0.26, 0.18)][i], 1, 1 if i % 2 else -1)
    hen(1.2, 1.0, .05, (0.62, 0.34, 0.20), 1.1, -1); hen(-.1, 1.02, .05, (0.80, 0.76, 0.68), 1.05, 1)
    for q in (-.75, 0, .75):
        F.box("nest", (0.66, 0.54, 0.30), q, .72, 1.03 + r.uniform(0, .02), (.5, .1, .06))
    for i in range(24):
        F.box("nest", (0.70, 0.58, 0.32), r.uniform(-1.2, 1.3), r.uniform(.7, 1.2), .1, (r.uniform(.08, .2), .02, .02), 0, 0)
    F.box("trf2", P.TIN, -.5, .95, .1, (.7, .16, .1)); F.box("corn", (0.76, 0.60, 0.26), -.5, .95, .15, (.62, .1, .02)); P.sacks(F.k, r, *F.at(-1.25, .5, 0)[:2], 2, 0, .1)


def dye(F, r):
    """three vats and everything that has ever been dipped in them"""
    cs = [(0.20, 0.34, 0.56), (0.66, 0.20, 0.20), (0.76, 0.54, 0.18)]
    for i, (t, o) in enumerate(((-1.02, .55), (-.1, .5), (.82, .58))):
        F.k.rod("vat", (0.50, 0.40, 0.32), F.at(t, o, 0), F.at(t, o, .74), .4, .43, 20); F.k.rod("fr", P.IRON, F.at(t, o, .16), F.at(t, o, .21), .425, .425, 20); F.k.rod("fr", P.IRON, F.at(t, o, .58), F.at(t, o, .63), .44, .44, 20)
        F.cyl("dy%d" % i, cs[i], t, o, .74, .37, .008, 20)
        for j in range(5):
            F.blob("dyl%d" % i, P.tone(cs[i], 1.35), t + r.uniform(-.2, .2), o + r.uniform(-.2, .2), .752, (.14, .1, .012), j, .3, 7)
        for j in range(5):                             # it ran down the side and over the stones
            a = r.uniform(-.2, 3.3)
            F.box("dy%d" % i, cs[i], t + math.cos(a) * .435, o + math.sin(a) * .435, .55, (.05, .05, r.uniform(.2, .5)))
        for j in range(7):
            F.cyl("dyp%d" % i, P.tone(cs[i], .75), t + r.uniform(-.45, .45), o + r.uniform(.35, .7), .085 + (i * 7 + j) * .0002, r.uniform(.08, .24), .003, 12)
        F.k.rod("plank0", P.WOOD, F.at(t + .1, o, .5), F.at(t - .2, o - .34, 1.7), .025, .025, 5)
    F.k.rod("pole", P.WOOD, F.at(-1.5, .2, 2.3), F.at(1.5, .2, 2.3), .03, .03, 6)
    for i in range(6):
        c = P.tone(cs[i % 3], r.uniform(.9, 1.3))
        t = -1.22 + i * .48
        h = r.uniform(.8, 1.25)
        P.L.cloth(F.k, "cl_d%d" % i, c, F.at(t - .2, .22, 2.31), F.at(t + .2, .22, 2.31), F.at(t + .2, .3, 2.3 - h), F.at(t - .2, .3, 2.32 - h), sag=.04, seed=i)
    for q in (-1.45, 1.45):
        F.k.rod("fr", P.IRON, F.at(q, .02, 2.3), F.at(q, .2, 2.3), .02, .02, 4)
    for i in range(3):
        F.k.rod("jar%d" % i, P.tone(cs[i], .8), F.at(1.42, .3 + i * .24, 0), F.at(1.42, .3 + i * .24, .26), .09, .08, 9)


def meters(F, r):
    """the house's meters, and everybody else's, tapped"""
    F.box("mbd", (0.34, 0.26, 0.21), 0, .08, 1.5, (1.8, .05, 1.3))
    for i in range(8):
        t, z = -.66 + (i % 4) * .44, 1.83 - (i // 4) * .56
        c = P.tone(P.TIN, r.choice([.7, .85, 1.0]))
        F.box("mt%d" % int(c[0] * 99), c, t, .18, z, (.3, .18, .42)); F.k.rod("gau", (0.78, 0.74, 0.64), F.at(t, .265, z + .08), F.at(t, .285, z + .08), .09, .09, 12); F.box("dark", P.DARK, t, .29, z + .08, (.1, .01, .02), 0, r.uniform(-1, 1))
        F.box(("glow_g", "glow_r")[i in (2, 5)], ((.42, .95, .50), (1.0, .30, .20))[i in (2, 5)], t + .08, .275, z - .12, (.045, .015, .045))
    for i in range(16):
        t = r.uniform(-.8, .8)
        c = [WIRE, (0.34, 0.16, 0.12), (0.20, 0.24, 0.25), (0.60, 0.44, 0.18)][i % 4]
        F.k.wire(F.at(t, .2, r.choice([1.05, 1.6, 2.05])), F.at(t + r.uniform(-.7, .7), .13, r.choice([2.6, 2.9, .5, .8])), r.uniform(.05, .3), .016, "wir%d" % (i % 4), c, 8)
    F.box("swb", (0.30, 0.36, 0.36), .72, .22, .62, (.46, .26, .64)); F.box("swd", P.tone((0.30, 0.36, 0.36), 1.25), 1.0, .5, .62, (.05, .44, .62), 0, 0); F.box("wrn", (0.80, 0.62, 0.18), 1.03, .5, .7, (.012, .2, .18)); F.box("dark", P.DARK, .72, .355, .62, (.38, .01, .54))
    for i in range(6):
        F.box("brs", (0.70, 0.52, 0.26), .6 + (i % 3) * .12, .37, .5 + (i // 3) * .22, (.06, .03, .12))
    F.k.rod("cnd", P.tone(P.TIN, .7), F.at(-.8, .12, 0), F.at(-.8, .12, 3.3), .05, .05, 8); F.k.rod("cnd", P.tone(P.TIN, .55), F.at(-.62, .12, 2.1), F.at(-.62, .12, 3.3), .035, .035, 8)
    litter(F, r, 5, -.8, .9, .4, .55)


def cellar(F, r):
    """a hatch to a cellar, one wing open and a light on below"""
    F.box("stn", (0.50, 0.46, 0.41), 0, .06, .3, (1.7, .12, .6))
    for q in (-.85, .85):
        F.box("stn", (0.50, 0.46, 0.41), q, .55, .17, (.16, 1.0, .34))
    F.box("stn", (0.50, 0.46, 0.41), 0, 1.02, .1, (1.86, .14, .2)); F.box("dark", P.DARK, 0, .55, .06, (1.55, .85, .06))
    for i in range(4):
        F.box("glow_c", (1.0, .62, .30), -.4, .3 + i * .19, .092 - i * .004, (.6, .12, .01))
    for i in range(4):
        key, c = F.k.pick(r, "hw", (0.28, 0.36, 0.34), (.8, 1.0, 1.15))
        F.box(key, c, .1 + i * .19, .55, .29, (.18, .98, .06), -.0)
        F.box(key, c, -.88, .1 + i * .22, .8, (.06, .2, .86), 0, 0)       # the open wing stands up against its cheek
    F.k.rod("fr", P.IRON, F.at(.1, .3, .34), F.at(.68, .3, .34), .02, .02, 5); F.k.rod("fr", P.IRON, F.at(.1, .8, .34), F.at(.68, .8, .34), .02, .02, 5); F.k.rod("fr", P.IRON, F.at(.16, .62, .38), F.at(.16, .48, .38), .025, .025, 6)
    P.drum(F.k, r, *F.at(1.25, .45, 0)[:2], 0, .26, .7, (0.36, 0.26, 0.18)); P.crate(F.k, r, *F.at(-1.2, .5, 0)[:2], 0, .46, .4); P.tin(F, r, .3, 1.3, .8, .5, .1)


def rain(F, r):
    """a downpipe that let go, a barrel to catch it, and the green that lives off both"""
    F.k.rod("pipe1", P.tone(P.TIN, .75), F.at(0, .14, 1.9), F.at(0, .14, 3.6), .07, .07, 9); F.k.rod("pipe1", P.tone(P.TIN, .75), F.at(0, .14, 1.92), F.at(.16, .42, 1.55), .07, .07, 9); F.box("fr", P.IRON, 0, .1, 2.8, (.24, .18, .06)); F.k.rod("pipe1", P.tone(P.TIN, .6), F.at(-.42, .22, .04), F.at(-.62, .12, 1.3), .07, .07, 9)
    F.k.rod("brl", (0.40, 0.30, 0.22), F.at(.2, .48, 0), F.at(.2, .48, .45), .3, .36, 18); F.k.rod("brl", (0.40, 0.30, 0.22), F.at(.2, .48, .45), F.at(.2, .48, .92), .36, .31, 18)
    for z in (.12, .44, .8):
        F.k.rod("fr", P.IRON, F.at(.2, .48, z), F.at(.2, .48, z + .05), .368, .368, 18)
    F.cyl("wat", (0.30, 0.42, 0.44), .2, .48, .92, .285, .01, 18); F.k.rod("drp", (0.70, 0.80, 0.82), F.at(.16, .42, 1.5), F.at(.18, .46, .94), .012, .012, 4)
    for i in range(46):
        g = r.choice([(0.33, 0.40, 0.20), (0.27, 0.35, 0.19), (0.24, 0.27, 0.17)])
        z = 2.4 * r.random() ** 1.6
        F.blob(ckey("mo", g), g, r.gauss(0, .16 + .2 * (1 - z / 2.4)), .1, z + .06, (r.uniform(.08, .26), .05, r.uniform(.1, .3)), i, .4, 6)
    for i in range(12):
        g = r.choice([(0.32, 0.44, 0.22), (0.40, 0.48, 0.24)])
        t, o = r.uniform(-.7, .8), r.uniform(.15, .75)
        for j in range(4):
            F.k.rod(ckey("fern", g), g, F.at(t, o, .05), F.at(t + r.uniform(-.24, .24), o + r.uniform(-.1, .2), r.uniform(.2, .44)), .025, .008, 4)
    wet(F, r, 8, -.6, .8, .6, .85); F.k.rod("tin_k", P.TIN, F.at(.72, .6, 0), F.at(.72, .6, .26), .11, .13, 10)


def stash(F, r):
    """sealed cases with somebody's mark on them, under a net, waiting for night"""
    cc = (0.36, 0.38, 0.33)
    for i, (t, o, z, w, h) in enumerate(((-.85, .42, 0, .95, .55), (.12, .4, 0, .9, .55), (1.02, .42, 0, .75, .5), (-.55, .4, .56, .9, .5), (.42, .38, .56, .85, .52), (-.1, .38, 1.1, .85, .46))):
        key, c = F.k.pick(r, "cs", cc, (.8, .95, 1.1))
        F.box(key, c, t, o, z + h / 2, (w, .64, h), 0, r.uniform(-.02, .02))
        for q in (-.34, .34):
            F.box("csb", P.tone(cc, .6), t + q * w, o, z + h / 2, (.06, .67, h + .02))
        F.box("csl", (0.78, 0.72, 0.58), t + .02, o + .328, z + h * .55, (.26, .012, .18)); F.box("csm", (0.62, 0.20, 0.15), t + .02, o + .337, z + h * .55, (.1, .01, .1), 0, .78)
    P.L.cloth(F.k, "cl_net", (0.27, 0.31, 0.24), F.at(-1.35, .1, 1.35), F.at(.6, .06, 1.72), F.at(.35, .78, 1.6), F.at(-1.3, .82, .85), sag=.14, seed=6)
    for i in range(5):
        F.k.rod("rope", (0.62, 0.52, 0.36), F.at(-1.2 + i * .32, .8, 1.0 + i * .14), F.at(-1.25 + i * .34, .86, .05), .014, .014, 4)
    F.box("dol", P.TIN, 1.3, .8, .7, (.42, .05, 1.35), -.2); F.box("dol2", P.IRON, 1.3, 1.0, .06, (.42, .3, .04))
    for q in (1.12, 1.48):
        F.k.rod("tyre", (0.14, 0.13, 0.14), F.at(q - .03, .92, .11), F.at(q + .03, .92, .11), .11, .11, 10)
    litter(F, r, 8, -1.2, 1.1, .85, 1.1)


#        draw, width along the wall, depth, height
LEANS2 = {"stair": (stair, 3.4, 1.05, 5.4), "shrine": (shrine, 1.8, .9, 2.3), "cards": (cards, 2.8, 1.3, 2.4), "mend": (mend, 3.2, 1.2, 2.4), "wash": (wash, 3.0, 1.15, 1.9), "door": (door, 2.7, 1.0, 3.3),
          "den": (den, 2.4, .75, 2.9), "paint": (paint, 3.0, .5, 2.5), "pipes": (pipes, 3.3, .65, 2.1), "scrap": (scrap, 3.0, 1.15, 2.0), "coop": (coop, 2.6, 1.1, 1.9), "dye": (dye, 3.2, 1.1, 2.4),
          "meters": (meters, 2.1, .55, 3.3), "cellar": (cellar, 2.9, 1.1, 1.3), "rain": (rain, 1.8, .85, 3.6), "stash": (stash, 3.0, 1.05, 1.9)}


# ------------------------------------------------------------------ over a lane and across its mouth
class Cross:
    """u across the lane, v along it"""
    def __init__(self, k, east):
        self.k, self.e = k, east

    def at(self, u, v, z):
        return (v, u, z) if self.e else (u, v, z)

    def box(self, key, c, u, v, z, su, sv, h, roll=0.0):
        self.k.box(key, c, self.at(u, v, z), (sv, su, h) if self.e else (su, sv, h), (roll, 0, 0) if self.e else (0, -roll, 0))

    def rod(self, key, c, a, b, r0, r1=None, n=6):
        self.k.rod(key, c, self.at(*a), self.at(*b), r0, r0 if r1 is None else r1, n)


def gate(X, r, a):
    """an iron gate between two posts, one wing open for good, a chain that locks nothing"""
    for q in (-1, 1):
        X.box("mort", P.MORTAR, q * (a - .17), 0, 1.2, .34, .4, 2.4)
        for i in range(14):
            for f in (-1, 1):
                key, c = X.k.pick(r, "brk", P.BRICK, (.66, .8, .94, 1.06, 1.18))
                X.box(key, c, q * (a - .17), f * .15, .09 + i * .165, .37, .14, .14)
        X.box("cope", P.tone(P.PALE, .8), q * (a - .17), 0, 2.46, .5, .52, .12); X.k.blob("cope", P.tone(P.PALE, .8), X.at(q * (a - .17), 0, 2.64), (.3, .3, .3), 1, .02, 10)
    w = a - .4
    c = (0.20, 0.32, 0.30)
    for i in range(8):                                 # the shut wing
        u = -a + .4 + (i + .5) * w / 8
        X.rod("gt", c, (u, 0, .12), (u, 0, 2.05 + .2 * math.sin((i + .5) / 8 * 1.5)), .02); X.k.blob("gt", c, X.at(u, 0, 2.12 + .2 * math.sin((i + .5) / 8 * 1.5)), (.06, .06, .14), 1, .02, 6)
        v = -.1 - (i + .5) * w / 8                     # the open one, back along the wall
        X.rod("gt", c, (a - .42, v, .12), (a - .42, v, 2.05 + .2 * math.sin((i + .5) / 8 * 1.5)), .02); X.k.blob("gt", c, X.at(a - .42, v, 2.12 + .2 * math.sin((i + .5) / 8 * 1.5)), (.06, .06, .14), 1, .02, 6)
    for z in (.3, 1.1, 1.9):
        X.rod("gt", c, (-a + .38, 0, z), (-.02, 0, z), .028); X.rod("gt", c, (a - .42, -.05, z), (a - .42, -w - .1, z), .028)
    X.rod("chn", P.RUST, (-.08, .03, 1.15), (-.04, .06, .7), .025); X.box("sg1", (0.60, 0.46, 0.20), -a / 2 - .2, -.04, 1.45, .55, .03, .34, .06); X.box("ink1", (0.20, 0.16, 0.14), -a / 2 - .2, -.06, 1.47, .36, .02, .06, .06)


def veil(X, r, a):
    """a beam with short curtains to walk through, a lantern either side: somebody cooks in there"""
    for q in (-1, 1):
        X.box("pst", (0.34, 0.24, 0.18), q * (a - .1), 0, 1.35, .18, .2, 2.7); X.rod("wire0", WIRE, (q * (a - .42), -.22, 2.75), (q * (a - .42), -.22, 2.35), .012); X.k.blob("glow_lr", (1.0, .48, .26), X.at(q * (a - .42), -.22, 2.15), (.3, .3, .4), 1, .02, 12); X.box("fr", P.IRON, q * (a - .42), -.22, 2.37, .15, .15, .04); X.box("fr", P.IRON, q * (a - .42), -.22, 1.93, .13, .13, .04)
    X.box("pst", (0.34, 0.24, 0.18), 0, 0, 2.76, 2 * a, .24, .2)
    for i in range(int(2 * a / .22)):
        X.box("til%d" % (i % 3), P.tone((0.27, 0.38, 0.36), (.8, 1, 1.2)[i % 3]), -a + .12 + i * .22, 0, 2.95, .2, .74, .06)
    n = 5
    c = (0.24, 0.34, 0.46)
    w = (2 * a - 1.2) / n
    for i in range(n):
        u = -a + .6 + i * w
        X.k.grid("cl_v%d" % (i % 2), P.tone(c, (1, 1.12)[i % 2]), lambda p, q, u=u, i=i: X.at(u + .03 + (w - .06) * p, -.02 - .12 * q + .05 * math.sin(p * 5 + i), 2.66 - .82 * q), 5, 6)
        X.box("cl_vm", (0.78, 0.72, 0.60), u + w / 2, -.13, 2.3, w * .5, .02, .1, r.uniform(-.2, .2)); X.box("cl_vm", (0.78, 0.72, 0.60), u + w / 2, -.13, 2.3, .06, .02, .34)


def bridge(X, r, a):
    """planks from one window to the other: the short way over"""
    for v in (-.42, .42):
        X.box("bm", (0.32, 0.24, 0.18), 0, v, 3.5, 2 * a, .12, .2)
        X.rod("rope", (0.62, 0.52, 0.36), (-a, v, 4.5), (0, v, 4.38), .02); X.rod("rope", (0.62, 0.52, 0.36), (0, v, 4.38), (a, v, 4.5), .02)
        for i in range(5):
            u = -a + .3 + i * (2 * a - .6) / 4
            X.rod("plank0", P.WOOD, (u, v, 3.55), (u, v, 4.42), .03)
    n = int(2 * a / .22)
    for i in range(n):
        if i != n // 2 + 1:
            key, c = X.k.pick(r, "plank", P.WOOD, (.75, .9, 1.05, 1.2))
            X.box(key, c, -a + (i + .5) * 2 * a / n, r.uniform(-.05, .05), 3.63, 2 * a / n - .03, 1.0, .05)
    c = P.CLOTHS[1]
    X.box(ckey("cl", c), c, -.5, -.45, 4.05, .8, .05, .7); P.plant(X.k, r, *X.at(.8, .25, 3.66), .17); X.rod("wire0", WIRE, (.3, -.42, 3.5), (.3, -.42, 3.12), .012); X.k.blob("glow_ln", GLOW, X.at(.3, -.42, 3.0), (.17, .17, .24), 1, .02, 8)


def lamps(X, r, a):
    """paper lanterns, whoever had them, zigzag from wall to wall"""
    cs = [(1.0, .66, .34), (1.0, .42, .26), (.96, .80, .48)]
    for j, (v0, v1, z) in enumerate(((-1.6, -.5, 3.7), (-.5, .6, 3.9), (.6, 1.7, 3.75))):
        p = X.k.wire(X.at(-a if j % 2 == 0 else a, v0, z + .4), X.at(a if j % 2 == 0 else -a, v1, z + .5), .55, .014, "wire0", n=12)
        for i in (2, 5, 8, 10):
            q = p[i]
            s = r.choice([.2, .26, .32])
            k = (i + j) % 3
            X.k.rod("wire0", WIRE, q, q - P.Vector((0, 0, .12)), .01, .01, 4); X.k.blob("glow_p%d" % k, cs[k], tuple(q - P.Vector((0, 0, .14 + s * .5))), (s, s, s * r.choice([1.0, 1.35])), 1, .02, 10); X.k.box("fr", P.IRON, tuple(q - P.Vector((0, 0, .12))), (.09, .09, .03))


def props(X, r, a):
    """timbers that hold two old houses apart"""
    c = (0.36, 0.27, 0.20)
    for v, z in ((-.7, 3.3), (.7, 3.9)):
        X.box("bm", c, 0, v, z, 2 * a, .22, .24); X.box("bm2", P.tone(c, .8), 0, v, z + .9, 2 * a, .2, .2)
        for q in (-1, 1):
            X.box("bm2", P.tone(c, .8), q * (a - .06), v, z + .4, .12, .6, 1.9); X.rod("bm", c, (q * (a - .1), v, z + .2), (q * .3, v, z + .8), .08); X.box("fr", P.IRON, q * (a - .16), v, z, .1, .3, .32)
    for i in range(3):                                 # birds have noticed
        g = (0.36, 0.38, 0.42)
        u = -.6 + i * .42
        X.k.blob("pig", g, X.at(u, -.7, 3.52), (.18, .16, .17), i, .05, 8); X.k.blob("pig2", P.tone(g, .7), X.at(u + .08, -.7, 3.62), (.09, .09, .1), 1, .02, 6)
    P.laundry(X.k, r, X.at(-a, 0, 4.4), X.at(a, .1, 4.5), .22, .7)


OVER = {"gate": (gate, True, 2.7), "veil": (veil, True, 3.0), "bridge": (bridge, False, 4.5), "lamps": (lamps, False, 4.4), "props": (props, False, 5.0)}   # draw, stands on the ground, height


def over(name, east):
    fn, foot, h = OVER[name]
    wide = 3.3

    def go(k, r):
        fn(Cross(k, east), r, wide / 2)
    return go, ((.5, wide) if east else (wide, .5)) if foot else (0, 0), h


# ------------------------------------------------------------------ standing free
def fire(k, r):
    """a drum with holes punched in it, whatever burns, boxes to sit on round it"""
    c = P.RUST
    k.cyl("dru", c, (0, 0, .05), .29, .78, 16)
    for z in (.1, .42, .78):
        k.cyl("drr", P.tone(c, .7), (0, 0, z), .305, .05, 16)
    for i in range(10):
        a = i * TAU / 10
        k.box("glow_f", (1.0, .48, .18), (math.cos(a) * .287, math.sin(a) * .287, .28 + .28 * (i % 2)), (.07, .07, .09), (0, 0, a))
    k.cyl("glow_c", (1.0, .55, .22), (0, 0, .8), .25, .02, 14)
    for i in range(5):
        a = r.uniform(0, TAU)
        k.rod("brn", (0.16, 0.12, 0.11), (math.cos(a) * .1, math.sin(a) * .1, .7), (math.cos(a) * .3, math.sin(a) * .3, 1.1), .035, .03, 5)
    P.crate(k, r, -.95, -.15, 0, .5, .4); P.crate(k, r, .5, .9, 0, .5, .42); k.box("cl_x", P.CLOTHS[1], (.5, .9, .45), (.46, .46, .06))
    k.box("so2", (0.42, 0.30, 0.26), (.95, -.35, .24), (.5, .7, .4), (0, 0, .2))
    for i in range(7):
        key, q = k.pick(r, "plank", P.WOOD, (.7, .9, 1.1))
        k.box(key, q, (-.5 + r.uniform(-.25, .25), .75 + r.uniform(-.2, .2), .08 + i * .03), (r.uniform(.5, .8), .1, .05), (0, 0, r.uniform(-.5, .5)))
    for i in range(14):
        k.cyl("ash%d" % (i % 2), ((0.34, 0.31, 0.29), (0.22, 0.20, 0.19))[i % 2], (r.gauss(0, .4), r.gauss(0, .4), .085 + i * .0002), r.uniform(.06, .2), .003, 9)


def barrow(k, r):
    """a handcart, half unloaded"""
    for q in (-1, 1):
        k.rod("tyre", (0.24, 0.18, 0.14), (-.1, q * .46, .42), (-.1, q * .52, .42), .42, .42, 18); k.rod("dark", P.DARK, (-.1, q * .44, .42), (-.1, q * .54, .42), .33, .33, 18)
        for i in range(6):
            a = i * TAU / 6
            k.rod("plank0", P.WOOD, (-.1, q * .5, .42), (-.1 + math.cos(a) * .36, q * .5, .42 + math.sin(a) * .36), .025, .025, 4)
        k.rod("plank1", P.WOOD, (.7, q * .36, .56), (1.65, q * .33, .3), .035, .03, 6); k.box("ct", (0.46, 0.26, 0.20), (-.1, q * .4, .74), (1.7, .05, .26))
    k.box("plank2", P.WOOD, (-.1, 0, .6), (1.7, .8, .06)); k.box("ct", (0.46, 0.26, 0.20), (-.94, 0, .74), (.05, .8, .26))
    P.crate(k, r, -.55, .08, .64, .55, .42); P.crate(k, r, .1, -.05, .64, .5, .4, None, (0.30, 0.40, 0.42))
    for i in range(3):
        c = [(0.62, 0.50, 0.34), (0.55, 0.44, 0.31)][i % 2]
        k.blob(ckey("sck", c), c, (-.2 + i * .28, .1 * (i % 2), 1.12), (.5, .4, .24), i, .12, 10)
    k.rod("rope", (0.62, 0.52, 0.36), (-.7, -.42, .86), (.3, .42, 1.2), .016, .016, 4)


FREE = {"fire": (fire, (.8, .8), 1.1), "barrow": (barrow, (2.4, 1.1), 1.3)}


# ------------------------------------------------------------------ three more paths
def pave(kind, seed, east):
    def go(k):
        r = random.Random(seed)
        N, V = P.noise.noise, P.Vector

        def put(key, c, u, v, z, su, sv, h, rot=0.0):
            if east:
                k.box(key, c, (u, v, z), (su, sv, h), (0, 0, rot))
            else:
                k.box(key, c, (-v, u, z), (sv, su, h), (0, 0, rot))

        def disc(key, c, u, v, z, s):
            k.cyl(key, c, (u, v, z) if east else (-v, u, z), s, .003, 14)
        base = {"mud": (0.36, 0.27, 0.21), "brick": (0.40, 0.31, 0.25), "slab": (0.34, 0.28, 0.24)}[kind]

        def bed(a, b):
            u, v = -LEN / 2 - .1 + (LEN + .2) * a, (b - .5) * (WIDE + .1 + .22 * N(V((a * 5, b * 3, seed))))
            return ((u, v) if east else (-v, u)) + (.01 + .02 * N(V((u * 1.7, v * 1.7, seed))),)
        k.grid("dirt", base, bed, 20, 12)
        if kind == "mud":                              # planks over mud, two and three wide
            for i in range(22):
                disc("mud%d" % (i % 2), ((0.27, 0.21, 0.17), (0.31, 0.24, 0.19))[i % 2], r.uniform(-1.8, 1.8), r.uniform(-1.4, 1.4), .036 + i * .0002, r.uniform(.15, .42))
            for i in range(12):
                q = r.choice([-1, 1])
                disc("pud", (0.27, 0.32, 0.33), r.uniform(-1.8, 1.8), q * r.uniform(.8, 1.3), .044 + i * .0002, r.uniform(.12, .34))
            for q in (-1.45, 0, 1.45):
                put("bm", (0.28, 0.21, 0.16), q, 0, .05, .14, 1.35, .06)
            for i in range(5):
                u, v = -LEN / 2, -.5 + i * .25
                while u < LEN / 2 - .05:
                    w = min(r.uniform(1.0, 2.2), LEN / 2 - u)
                    if r.random() > .09:
                        key, c = k.pick(r, "plank", (0.50, 0.39, 0.29), (.7, .84, .98, 1.12))
                        put(key, c, u + w / 2, v + r.uniform(-.015, .015), .1 + r.uniform(-.008, .008), w - .03, .225, .045, r.uniform(-.012, .012))
                        for e in (.08, w - .08):
                            put("nail", (0.22, 0.17, 0.15), u + e, v, .124, .03, .03, .004)
                    u += w
        elif kind == "brick":                          # bricks on edge, herringbone, dipping where the drain fell in
            for i in range(-22, 23):
                for j in range(-22, 23):
                    for w in (0, 1):                   # an L of two bricks, stepping down the diagonal
                        x, y = i * .12 + j * .24 * 1.0, i * .12 - j * .24 * 1.0
                        x, y = x + (0 if w else .06), y + (.18 if w else 0)
                        u, v = (x + y) * .7071, (x - y) * .7071
                        if abs(u) > LEN / 2 or abs(v) > WIDE / 2 - .1 or r.random() < .04 or N(V((u * .7, v * .7, seed))) > .42:
                            continue
                        key, c = k.pick(r, "hb", (0.55, 0.34, 0.25), (.68, .82, .95, 1.06, 1.2))
                        put(key, c, u, v, .05 + .02 * abs(v) + r.uniform(-.006, .006), .225, .105, .06, (-.785 if w else .785) + r.uniform(-.03, .03))
            put("gutw", (0.16, 0.18, 0.19), 0, 1.32, .06, LEN, .2, .02)
            for i in range(12):
                disc("wet%d" % (i % 2), ((0.30, 0.36, 0.38), (0.22, 0.25, 0.26))[i % 2], r.uniform(-1.8, 1.8), 1.32 + r.uniform(-.05, .05), .072 + i * .0002, r.uniform(.05, .11))
        else:                                          # old cast slabs, cracked and sunk, water standing on them
            u = -LEN / 2
            for i in range(3):
                w = LEN / 3
                for v, d in ((-.82, 1.55), (.82, 1.55)):
                    key, c = k.pick(r, "cst", (0.45, 0.43, 0.41), (.82, .94, 1.06))
                    put(key, c, u + w / 2, v, .045 + r.uniform(-.01, .012), w - .05, d, .06, r.uniform(-.015, .015))
                    x, y = u + r.uniform(.2, w - .2), v - d / 2
                    for _ in range(7):                 # a crack from edge to edge
                        x2, y2 = x + r.uniform(-.14, .14), y + d / 7
                        a_, b_ = ((x, y), (x2, y2)) if east else ((-y, x), (-y2, x2))
                        k.rod("crk", (0.22, 0.19, 0.18), (*a_, .078), (*b_, .078), .014, .012, 4)
                        x, y = x2, y2
                u += w
            for px, py, s in ((-1.1, .3, .7), (.9, -.7, .55), (1.4, .9, .4)):
                for i in range(8):
                    a, q = r.uniform(0, TAU), r.uniform(0, s)
                    disc("dmp", (0.33, 0.32, 0.31), px + math.cos(a) * q * 1.3, py + math.sin(a) * q * .8, .084 + i * .0001, r.uniform(.2, .36) * s * 1.6)
                for i in range(7):
                    a, q = r.uniform(0, TAU), r.uniform(0, s * .6)
                    disc("pud", (0.30, 0.37, 0.40), px + math.cos(a) * q * 1.2, py + math.sin(a) * q * .7, .087 + i * .0002, r.uniform(.18, .34) * s * 1.4)
            for i in range(3):
                put("ypt", (0.62, 0.50, 0.22), -1.2 + i * 1.1, -.05, .085, .5, .07, .004, r.uniform(-.02, .02))
        for i in range(38):                            # the feet of the walls: green and black
            q = r.choice([-1, 1])
            c = r.choice([A.MOSS, A.MOSS, (0.24, 0.27, 0.17), (0.22, 0.19, 0.17)])
            p = (r.uniform(-1.95, 1.95), q * r.uniform(1.22, 1.6))
            k.blob(ckey("moss", c), c, (*(p if east else (-p[1], p[0])), .06), (r.uniform(.1, .34), r.uniform(.1, .3), .06), i, .4, 7)
        for i in range(30):
            c = r.choice([P.PALE, P.PALE, P.TIN, P.RUST, (0.26, 0.22, 0.20), P.CLOTHS[0], P.CLOTHS[1]])
            put(ckey("lit", c), c, r.uniform(-1.95, 1.95), r.choice([-1, 1]) * r.triangular(.2, 1.6, 1.4), .13, r.uniform(.06, .24), r.uniform(.05, .16), .03, r.uniform(0, 3))
        for i in range(9):
            q, u = r.choice([-1, 1]) * r.uniform(1.25, 1.6), r.uniform(-1.9, 1.9)
            x, y = (u, q) if east else (-q, u)
            g = r.choice([(0.42, 0.42, 0.22), (0.32, 0.38, 0.20)])
            for j in range(5):
                k.rod(ckey("wd", g), g, (x, y, .04), (x + r.uniform(-.16, .16), y + r.uniform(-.16, .16), r.uniform(.14, .34)), .022, .008, 4)
    return go


NEW, NEW_G = {}, {}
A.LEANS.update(LEANS2)
for _i, _n in enumerate(LEANS2):
    NEW["al_%s_w" % _n], NEW["al_%s_s" % _n] = A.lean(_n, "W", 300 + _i), A.lean(_n, "S", 330 + _i)
for _i, _n in enumerate(OVER):
    NEW["al_%s_n" % _n], NEW["al_%s_e" % _n] = (*over(_n, False), 360 + _i), (*over(_n, True), 370 + _i)
for _i, (_n, _v) in enumerate(FREE.items()):
    NEW["al_" + _n] = (*_v, 380 + _i)
for _i, _n in enumerate(("mud", "brick", "slab")):
    NEW_G["lane_%s_n" % _n], NEW_G["lane_%s_e" % _n] = pave(_n, 20 + _i, False), pave(_n, 25 + _i, True)
A.THINGS.update(NEW)
A.GROUNDS.update(NEW_G)
A.UNDER += ["al_%s_%s" % (n, q) for n in OVER for q in "ne"]
