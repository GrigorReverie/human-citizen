"""Extras: things laid over a piece as pictures of their own, so one piece gives many (Grigor 01-01: "building base things and
then adding layers (even if multiple) on top to create variety"). Every piece of the game is now up to four layers:
    base    its own picture, plain
    colour  paint over its bare metal or wall (PieceLooks.PAINTS; no picture: the game mixes it)
    wear    rust, dust, sun-faded patches (no picture either)
    extras  drawn here: a roof's skylights, a tank's band, number or stairs. Any number of them on one base
An extra is drawn in place over its base with the base cut out (Cycles holdout) and named <base>.<extra>. What is written
against a roof (ROOFS) goes on every base that has a ROOFS line.

  python3 extras.py coarse <cells dir> [names]      6 cm a dot, normals, heights, glow, shadow card
  SHIP_AO=7 python3 extras.py fine <cells dir> [names]
  python3 extras.py pack <cells dir> <game>/pixel/extras      one small picture for all of them
"""
import json
import math
import os
import random
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import close as Q  # noqa: E402
import rich as R  # noqa: E402
import town as T  # noqa: E402

many, letters, CREAM = Q.many, R.letters, R.CREAM


# ------------------------------------------------------------------ roofs: what lets the light in. r = x0 y0 x1 y1 z
ROOFS = {"town_shed": (-4.6, -3.1, 2.6, 2.9, 4.87), "town_garage": (-5.4, -4.4, 5.4, 1.4, 5.38), "town_store": (-2.0, -3.6, 6.2, 1.4, 5.36)}


def strips(b, r):
    """clear sheets let into the roof, each another length"""
    x0, y0, x1, y1, z = r
    n = max(2, int((x1 - x0) / 2.6))
    for i in range(n):
        x = x0 + (x1 - x0) * (i + .5) / n
        d = (y1 - y0) * (.94, .72, .86)[i % 3]
        y = (y0 + y1) / 2 + (0, .5, -.3)[i % 3]
        b.box((x, y, z + .01), (1.02, d + .1, .05), b.m("frame", (.34, .34, .33)))
        b.box((x, y, z + .03), (.90, d, .05), b.m("glass", (.44, .54, .55)), glow=True)
        many(b, [((x + k, y, z + .06), (.05, d, .03)) for k in (-.3, 0, .3)], b.m("rib", (.60, .66, .64)))
        many(b, [((x, y - d / 2 + q, z + .065), (.96, .05, .02)) for q in np.arange(1.4, d, 1.5)], b.m("frame", (.34, .34, .33)))


def ridge(b, r):
    """one long lantern of glass standing along the roof"""
    x0, y0, x1, y1, z = r
    y, w, h = (y0 + y1) / 2, 1.7, .95
    b.box(((x0 + x1) / 2, y, z + .14), (x1 - x0 - .5, w + .1, .28), b.m("curb", (.42, .40, .37)))
    n = int((x1 - x0 - .7) / .9)
    L = n * .9
    xa = (x0 + x1) / 2 - L / 2
    tilt = math.atan2(h, w / 2)
    s = math.hypot(h, w / 2)
    for side in (-1, 1):
        o = b.box((xa + L / 2, y + side * w / 4, z + .28 + h / 2), (L, s, .04), b.m("glass", (.46, .58, .60)), glow=True)
        o.rotation_euler = (-side * tilt, 0, 0)
        for i in range(n + 1):
            b.line((xa + i * .9, y + side * w / 2, z + .29), (xa + i * .9, y, z + .30 + h), .035, b.m("bar", (.30, .33, .33)), segs=4)
        b.line((xa, y + side * w / 4, z + .31 + h / 2), (xa + L, y + side * w / 4, z + .31 + h / 2), .025, b.m("bar", (.30, .33, .33)), segs=4)
    b.line((xa - .1, y, z + .32 + h), (xa + L + .1, y, z + .32 + h), .06, b.m("cap", (.56, .55, .50)), segs=6)
    for x in (xa, xa + L):                      # its two gables
        for k in range(6):
            q = (k + .5) / 6
            b.box((x, y, z + .28 + h * q), (.05, w * (1 - q), h / 6), b.m("gable", (.50, .46, .40)))


def solar(b, r):
    """rows of solar panels tipped to the south on rails, the inverter box and its cable"""
    x0, y0, x1, y1, z = r
    rows = max(2, int((y1 - y0) / 2.1))
    n = int((x1 - x0 - .2) / 1.12)
    xa = (x0 + x1) / 2 - n * .56
    a = math.radians(24)
    rng = random.Random(8)
    for j in range(rows):
        y = y0 + (y1 - y0) * (j + .5) / rows
        for i in range(n):
            if rng.random() < .07:
                continue                       # (one went for spares)
            x = xa + (i + .5) * 1.12
            for (w, d, t, u, key, c) in ((1.06, 1.5, .05, 0, "pframe", (.62, .64, .64)), (.98, 1.42, .05, .012, "panel", (.10, .16, .30))):
                o = b.box((x, y, z + .46 + u), (w, d, t), b.m(key, c))
                o.rotation_euler = (a, 0, 0)
            for q in (-.47, 0, .47):
                o = b.box((x, y + q * math.cos(a), z + .49 + q * math.sin(a)), (.98, .025, .05), b.m("pline", (.42, .48, .58)))
                o.rotation_euler = (a, 0, 0)
            o = b.box((x, y, z + .49), (.025, 1.42, .05), b.m("pline", (.42, .48, .58)))
            o.rotation_euler = (a, 0, 0)
        for s in (-.55, .55):
            b.line((xa, y + s * math.cos(a), z + .42 + s * math.sin(a)), (xa + n * 1.12, y + s * math.cos(a), z + .42 + s * math.sin(a)), .03, b.m("rail", (.44, .45, .45)), segs=4)
            for i in range(0, n + 1, 2):
                b.line((xa + i * 1.12, y + s * math.cos(a), z), (xa + i * 1.12, y + s * math.cos(a), z + .42 + s * math.sin(a)), .03, b.m("rail", (.44, .45, .45)), segs=4)
    b.box((x1 - .25, y0 + .3, z + .3), (.4, .5, .6), b.m("inverter", (.66, .62, .52)))
    b.line((x1 - .25, y0 + .5, z + .05), (x1 - .25, y1 - .4, z + .05), .035, b.m("cable", (.13, .12, .12)), segs=5)


def domes(b, r):
    """round skylight domes in two rows on raised kerbs"""
    x0, y0, x1, y1, z = r
    n = max(2, int((x1 - x0) / 2.3))
    for j in (0, 1):
        for i in range(n):
            x, y = x0 + (x1 - x0) * (i + .5) / n, y0 + (y1 - y0) * (.27 + .46 * j)
            b.cyl((x, y, z + .12), .84, .24, b.m("kerb", (.58, .52, .44)), segs=26)
            b.cyl((x, y, z + .25), .78, .06, b.m("ring", (.34, .34, .33)), segs=26)
            b.glow.append(b.dome((x, y, z + .27), .70, .46, b.m("glass", (.50, .62, .64)), segs=22))
            for k in range(3):
                an = k * math.pi / 3 + .3
                p = [(x + .71 * math.cos(an) * math.cos(t), y + .71 * math.sin(an) * math.cos(t), z + .28 + .47 * math.sin(t)) for t in np.linspace(0, math.pi, 9)]
                for u, v in zip(p, p[1:]):
                    b.line(u, v, .022, b.m("bar", (.34, .36, .36)), segs=4)


# ------------------------------------------------------------------ the big tank (2.2 m radius, top at 4.9, rail at 5.9)
def round_wall(a, z, out=0.0, r=2.2):
    return ((r + out) * math.cos(a), (r + out) * math.sin(a), z)


def round_letters(b, word, a0, z, h, col, key="paint_l"):
    """letters painted round the drum, a0 = where their middle faces (radians)"""
    p = h / 6
    m = b.m(key, col)
    w = len(word) * 4 - 1
    for i, ch in enumerate(word):
        for r, row in enumerate(R.FONT.get(ch, "000000")):
            for c in range(3):
                if int(row) >> (2 - c) & 1:
                    a = a0 + (i * 4 + c - w / 2 + .5) * p / 2.2
                    o = b.box(round_wall(a, z + (2.5 - r) * p, .03), (.05, p * 1.04, p * 1.04), m)
                    o.rotation_euler = (0, 0, a)


def t_band(b):
    """a painted band with a thin dark line on either side"""
    b.cyl((0, 0, 3.64), 2.215, .56, b.m("paintband", CREAM), segs=40)
    for z in (3.33, 3.95):
        b.cyl((0, 0, z), 2.217, .06, b.m("paintline", (.24, .20, .17)), segs=40)


def t_num(b, n="07"):
    """its number, stencilled dark between the gauge and the pipes (light paint was lost on the yellow one)"""
    round_letters(b, n, math.radians(-114), 3.1, 1.02, (.17, .13, .10), "stencil")
    b.cyl((0, 0, 4.42), 2.215, .16, b.m("paintband", CREAM), segs=40)


def t_stairs(b):
    """stairs winding up round the drum to a landing"""
    st, tr = b.m("stair_rail", (.68, .52, .20)), b.m("tread", (.30, .29, .28))
    a0, a1, n = math.radians(-165), math.radians(-32), 24
    rail = []
    for i in range(n):
        t = i / (n - 1)
        a, z = a0 + (a1 - a0) * t, .25 + 4.55 * t
        o = b.box(round_wall(a, z, .42), (.78, .26, .05), tr)
        o.rotation_euler = (0, 0, a)
        q = round_wall(a, z, .80)
        if i % 3 == 0:
            b.line(q, (q[0], q[1], z + 1.0), .03, st, segs=5)
        rail.append(q)
    for up in (0.0, .55, 1.0):
        for p, q in zip(rail, rail[1:]):
            b.line((p[0], p[1], p[2] + up), (q[0], q[1], q[2] + up), .05 if up == 0 else .032, st, segs=5)
    for k in range(4):
        a = a1 + k * .11
        o = b.box(round_wall(a, 4.86, .42), (.80, .30, .06), tr)
        o.rotation_euler = (0, 0, a)
        q = round_wall(a, 4.86, .80)
        b.line(q, (q[0], q[1], 5.86), .03, st, segs=5)


def t_pipes(b):
    """a pump house's plumbing: two risers, a gauge cabinet, an overflow bent over the rim"""
    p, d, red = b.m("riser", (.60, .60, .57)), b.m("flange", (.34, .34, .34)), b.m("valve", (.62, .20, .14))
    for a, z1, r in ((-96, 4.5, .11), (-86, 3.2, .09)):
        a = math.radians(a)
        f, g = round_wall(a, .3, .26), round_wall(a, z1, .26)
        b.line(f, g, r, p, segs=12)
        b.line(g, round_wall(a, z1, -.2), r, p, segs=12)
        for z in np.arange(.9, z1, .95):
            b.cyl((f[0], f[1], z), r * 1.5, .07, d, segs=12)
        b.line(f, round_wall(a, .3, 1.5), r, p, segs=12)
        v = round_wall(a, .3, .9)
        b.cyl((v[0], v[1], .58), .20, .05, red, segs=14)
        b.line((v[0], v[1], .3), (v[0], v[1], .6), .035, d, segs=6)
    a = math.radians(-140)
    o = b.box(round_wall(a, 1.15, .18), (.36, .85, 1.25), b.m("cabinet", (.62, .58, .48)))
    o.rotation_euler = (0, 0, a)
    o = b.box(round_wall(a, 1.35, .37), (.03, .62, .5), b.m("gaugeface", (.16, .18, .19)))
    o.rotation_euler = (0, 0, a)
    for k in (-.15, .15):
        o = b.cyl(round_wall(a + k / 2.4, 1.38, .395), .11, .02, b.m("dial", (.86, .82, .70)), segs=14)
        o.rotation_euler = (0, math.pi / 2, a)


def t_mast(b):
    """on its roof: a whip and a small wind wheel, a red lamp"""
    st = b.m("pole", T.STEEL)
    b.line((-.9, .5, 5.2), (-.9, .5, 7.9), .05, st, segs=6)
    for k in range(3):
        an = k * math.tau / 3
        b.line((-.9, .5, 6.7), (-.9 + .8 * math.cos(an), .5 + .8 * math.sin(an), 5.25), .015, b.m("guy", (.2, .2, .2)), segs=4)
    many(b, [((-.9, .5, 7.2), (.9, .04, .04)), ((-.9, .5, 7.5), (.6, .04, .04))], st)
    b.cyl((-.9, .5, 7.98), .09, .14, b.m("beacon", (.95, .25, .15)), segs=10)
    b.glow.append(b.cyl((-.9, .5, 7.98), .10, .10, b.m("beacon", (.95, .25, .15)), segs=10))
    b.box((.9, .9, 5.55), (.7, .5, .6), b.m("box", (.58, .56, .50)))


# ------------------------------------------------------------------ the farm's silo (1.2 m radius)
def s_num(b):
    m = b.m("paintband", CREAM)
    b.cyl((0, 0, 3.15), 1.215, .5, m, segs=32)
    b.cyl((0, 0, 1.35), 1.215, .12, m, segs=32)


EXTRAS = {"%s.%s" % (k, n): (k, lambda b, f=f, r=r: f(b, r)) for k, r in ROOFS.items() for n, f in (("strips", strips), ("ridge", ridge), ("solar", solar), ("domes", domes))}
EXTRAS.update({"town_tank." + n: ("town_tank", f) for n, f in (("band", t_band), ("num", t_num), ("stairs", t_stairs), ("pipes", t_pipes), ("mast", t_mast))})
EXTRAS["farm_silo.band"] = ("farm_silo", s_num)
GROUND = ("stairs", "pipes")           # what reaches down beside its base and so throws a shadow of its own down there

FLAT = ("band", "num")                 # only paint: no shadow

HIDE = []


def register():
    for name, (base, fn) in EXTRAS.items():
        k0 = T.KINDS[base]

        def build(b, k0=k0, fn=fn):
            r = k0[0](b)
            under = list(b.root.children_recursive)
            b.glow.clear()
            fn(b)
            for ob in under:
                ob.is_holdout = True
            HIDE[:] = under
            return r[0] + 3.0, r[1]
        T.KINDS[name] = (build,) + tuple(k0[1:])
    top = T.top_camera

    def top_camera(n):
        for ob in HIDE:
            ob.hide_render = True              # (its shadow card is its own shape alone)
        return top(n)
    T.top_camera = top_camera


def pack(cells, out):
    from PIL import Image
    os.makedirs(os.path.join(out, "top"), exist_ok=True)
    lib = json.load(open(os.path.join(out, "../town/town_pieces.json")))["pieces"]
    cs = []
    for f in sorted(os.listdir(cells)):
        if f.endswith(".npz"):
            c = T.load_cell(os.path.join(cells, f))
            cs.append(c)
    cs.sort(key=lambda c: -c["col"].shape[0])
    W, P, x, y, row, pos = 1024, 2, 2, 2, 0, {}
    for c in cs:
        h, w = c["col"].shape[:2]
        if x + w + P > W:
            x, y, row = P, y + row + P, 0
        pos[c["name"]] = (x, y)
        x, row = x + w + P, max(row, h)
    H = -(-(y + row + P) // 8) * 8
    col, nh = np.zeros((H, W, 4), np.uint8), np.zeros((H, W, 4), np.uint8)
    nh[..., 3] = 255
    pieces = {}
    for c in cs:
        (x, y), (h, w) = pos[c["name"]], c["col"].shape[:2]
        n = c["nh"] if c["nh"].shape[2] == 4 else np.dstack([c["nh"], np.full((h, w), 255, np.uint8)])
        col[y:y + h, x:x + w], nh[y:y + h, x:x + w] = c["col"], n
        base = lib[c["name"].split(".")[0]]
        img = c["name"].replace(".", "_") + "_hb.png"
        Image.fromarray(c["top"]).save(os.path.join(out, "top", img))
        pieces[c["name"]] = {"kind": "layer", "biomes": ["any"], "tech": "frontier", "wear": "worn", "mechanics": [], "sway": 0.0, "size_m": [round(w * .06, 2), round(h * .06, 2)],
                             "height_m": 24.0, "real_height_m": round(c["h"], 2), "footprint_r": base["footprint_r"], "footprint_m": base["footprint_m"], "tint_slots": [], "states": {},
                             "m_per_px": .06, "glow": True, "anchor": [round(float(v), 1) for v in c["anchor"]], "atlas": "extras", "rect": [x, y, w, h], "of": c["name"].split(".")[0],
                             "source": "blender/pixel_town/extras.py",
                             "top": {"img": "res://pixel/extras/top/" + img, "range": 24.0, "size": [round(c["top_n"] * .08, 2)] * 2}}
        if c["name"].split(".")[1] in FLAT:
            del pieces[c["name"]]["top"]
    col, nh = T._atlas_bleed()(col, nh)
    Image.fromarray(col).save(os.path.join(out, "extras_col.png"), optimize=True)
    Image.fromarray(nh).save(os.path.join(out, "extras_nh.png"), optimize=True)
    json.dump({"atlases": {"extras": {"col": "res://pixel/extras/extras_col.png", "nh": "res://pixel/extras/extras_nh.png", "size": [W, H]}}, "pieces": pieces}, open(os.path.join(out, "extras.json"), "w"), indent=1)
    print("extras", W, "x", H, len(cs))


if __name__ == "__main__":
    mode = sys.argv.pop(1)
    if mode == "pack":
        pack(*sys.argv[1:3])
        sys.exit()
    T.MPP, T.TOP_MPP, T.RANGE = .06, .08, 24.0
    register()
    names = sys.argv[2].split(",") if len(sys.argv) > 2 and sys.argv[2] != "all" else sorted(EXTRAS)
    if len(sys.argv) > 3:
        a, n = (int(v) for v in sys.argv[3].split("/"))
        names = names[a::n]
    if mode == "coarse":
        T.C.SS = T.SS
        sc = T.C.reset()
        os.makedirs(sys.argv[1], exist_ok=True)
        for n in names:
            c = T.build_one(n, sc, "/tmp/extras_%d.exr" % os.getpid())
            T.save_cell(c, sys.argv[1])
            print(n, c["col"].shape, "edge", c["edge"], flush=True)
    else:
        sys.argv = [sys.argv[0], sys.argv[1], ",".join(names), "--again"]
        Q.main()
