"""A generated cave drawn (12-31): cave_plan.py lays it out from one number, cave.py's rock and light draw it, and this file
adds what is its land's own: the stone's colours, what grows and glows, what people left. A new kind of land is one more
entry in LANDS.

    python3 cave_gen.py <cells dir> <id> <seed> <size> <land> [out|cut]      (bpy; the cut takes about three minutes)
    then, in godot-game/game: python3 tools/pack_cave_gen.py <cells dir>
"""
import math
import os
import random
import sys

import bpy
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import cave as V  # noqa: E402
import cave_plan  # noqa: E402

T, C = V.T, V.T.C


def _dim(c, k):
    return tuple(min(1.0, v * k) for v in c)


LANDS = {
    # grey-green limestone under the forest: moss on every bed, roots down through the roof, pale fungus, green water
    "wood": {
        "rock": {"band": [(0.0, (0.36, 0.38, 0.34)), (0.10, (0.46, 0.47, 0.42)), (0.38, (0.38, 0.40, 0.36)),
                          (0.45, (0.44, 0.45, 0.39)), (0.74, (0.52, 0.52, 0.46)), (0.80, (0.40, 0.42, 0.37))],
                 "streak": [(0.0, (0.52, 0.60, 0.46)), (0.40, (0.76, 0.82, 0.68)), (0.50, (1, 1, 1)), (0.66, (0.92, 0.98, 0.84))],
                 "trodden": (0.38, 0.35, 0.29), "grit": (0.22, 0.23, 0.20), "scree": (0.45, 0.46, 0.41), "tilt": 0.05,
                 "bedtop": (0.30, 0.38, 0.22), "bedtop2": (0.38, 0.45, 0.26), "cutfloor": (0.36, 0.31, 0.24), "cutgrit": (0.30, 0.28, 0.23),
                 "cutsand": (0.33, 0.32, 0.22), "block": (0.46, 0.47, 0.42), "block2": (0.36, 0.40, 0.32), "loose": (0.44, 0.46, 0.40),
                 "chip": (0.42, 0.43, 0.37), "water": ((0.12, 0.22, 0.17), (0.04, 0.10, 0.08))},
        "strata": [(0.42, 0.44, 0.39), (0.50, 0.51, 0.45), (0.38, 0.41, 0.35), (0.54, 0.54, 0.47), (0.44, 0.46, 0.40)],
        "cap": (0.12, 0.13, 0.12), "floor": (0.31, 0.31, 0.27), "stal": (0.53, 0.52, 0.42), "stal2": (0.44, 0.45, 0.36),
        "fungus": ((0.40, 0.38, 0.24), (0.62, 0.60, 0.42)), "fungus_glow": (0.62, 0.80, 0.44),
        "crystal": None, "crystal_glow": (0.70, 0.95, 0.52), "roots": True, "timber": False,
        "leave": ["bedroll", "crate"], "hidden": "tin",
    },
    # white and rose salt under the flats: clean beds, cubes grown out of every crack, an ember light in the deep ones
    "salt": {
        "rock": {"band": [(0.0, (0.70, 0.64, 0.62)), (0.10, (0.82, 0.78, 0.75)), (0.38, (0.74, 0.62, 0.58)),
                          (0.45, (0.84, 0.80, 0.77)), (0.74, (0.78, 0.68, 0.64)), (0.80, (0.86, 0.83, 0.80))],
                 "streak": [(0.0, (0.72, 0.62, 0.58)), (0.36, (0.90, 0.84, 0.80)), (0.50, (1, 1, 1)), (0.70, (1.0, 0.95, 0.90))],
                 "trodden": (0.66, 0.61, 0.58), "grit": (0.47, 0.42, 0.41), "scree": (0.76, 0.72, 0.69), "tilt": 0.22,
                 "bedtop": (0.78, 0.76, 0.74), "bedtop2": (0.84, 0.82, 0.80), "cutfloor": (0.68, 0.64, 0.61), "cutgrit": (0.56, 0.51, 0.49),
                 "cutsand": (0.76, 0.74, 0.71), "block": (0.78, 0.74, 0.71), "block2": (0.72, 0.62, 0.59), "loose": (0.80, 0.77, 0.74),
                 "chip": (0.74, 0.70, 0.67), "water": ((0.22, 0.36, 0.37), (0.08, 0.17, 0.20))},
        "strata": [(0.78, 0.74, 0.71), (0.84, 0.81, 0.78), (0.74, 0.65, 0.62), (0.86, 0.84, 0.81), (0.77, 0.70, 0.67)],
        "cap": (0.19, 0.16, 0.17), "floor": (0.56, 0.51, 0.49), "stal": (0.80, 0.74, 0.70), "stal2": (0.72, 0.60, 0.56),
        "fungus": None, "fungus_glow": (1.0, 0.56, 0.30),
        "crystal": ((0.78, 0.66, 0.62), (0.86, 0.79, 0.75), (0.72, 0.52, 0.47)), "crystal_glow": (1.0, 0.56, 0.30), "roots": False, "timber": True,
        "leave": ["picks", "crate"], "hidden": "lantern",
    },
}


def lay(p, land):
    """sets cave.py up with this plan and this land's stone"""
    L = LANDS[land]
    V.SHAPES, V.BLOCKS, V.LEVELS = p["shapes"], p["blocks_c"], p["levels"]
    V.DROPS, V.WATER, V.SCREE, V.SQUEEZE, V.DEEP = (p.get(k, []) for k in ("drops", "water", "scree", "squeeze", "deep"))
    V.PIT = p.get("pit")
    V.BODY = p["body"]
    V.POOLS = [(x, y, 0.75) for x, y, _t in p["dress"]["drips"] if min(cave_plan._inside(s, x, y) for s in p["shapes"]) < -1.3
               and all(math.hypot(x - b[1], y - b[2]) > b[3] + 1.0 for b in p["blocks_c"]) and abs(cave_plan.floor(p, x, y)) < 0.05][:3]
    V.WHOLE = []
    V.ROCK, V.STRATA, V.CAP, V.FLOOR = L["rock"], L["strata"], L["cap"], L["floor"]
    V.DRESS = lambda b, fz, rng, on_floor: dress(b, p, L, fz, random.Random(p["seed"] * 7 + 1), on_floor)


# ------------------------------------------------------------------ things only some lands have
def cubes(b, x, y, z, L, seed, big=1.0):
    """salt grows in cubes: a crowd of them, each a little turned, out of one crack"""
    rng = random.Random(seed)
    ms = [b.m("cube%d" % i, c) for i, c in enumerate(L["crystal"])]
    lean = rng.uniform(0, math.tau)
    for k in range(20):
        s = (rng.uniform(0.34, 0.62) if k < 4 else rng.uniform(0.08, 0.28)) * big
        a, d = rng.uniform(0, math.tau), rng.uniform(0.0, 0.25 if k < 4 else 0.75) * big
        ob = b.box((x + math.cos(a) * d, y + math.sin(a) * d, z + s * 0.35 + (0.30 * big if k < 2 else 0.0)), (s, s * rng.uniform(0.85, 1.1), s * rng.uniform(0.9, 1.5)), ms[rng.randrange(3)])
        ob.rotation_euler = (0.35 * math.cos(lean) + rng.uniform(-0.25, 0.25), 0.35 * math.sin(lean) + rng.uniform(-0.25, 0.25), rng.uniform(0, 1.57))
        V._kind(b, ob, "b")


def root(b, pts, r0, m):
    """a root: a bent, thinning pipe through points"""
    cu = bpy.data.curves.new("root", "CURVE")
    cu.dimensions = "3D"
    cu.bevel_depth = 1.0
    cu.bevel_resolution = 2
    sp = cu.splines.new("NURBS")
    sp.points.add(len(pts) - 1)
    for i, q in enumerate(pts):
        sp.points[i].co = (*q, 1.0)
        sp.points[i].radius = r0 * (1.0 - 0.8 * i / (len(pts) - 1))
    sp.use_endpoint_u = True
    sp.order_u = 3
    ob = bpy.data.objects.new("root", cu)
    bpy.context.collection.objects.link(ob)
    bpy.context.view_layer.objects.active = ob
    ob.select_set(True)
    bpy.ops.object.convert(target="MESH")
    ob = bpy.context.object
    ob.data.materials.append(m)
    bpy.ops.object.shade_smooth()
    ob.select_set(False)
    C.attach(ob, b.root)


def pillar(b, x, y, z, r, h, L, rng, seed):
    """flowstone from floor to roof: skirt over skirt, each a little out from the one above, its colour a shade off"""
    tones = [b.m("tier%d" % k, _dim(L["stal"], q)) for k, q in enumerate((1.0, 0.90, 0.95, 0.84))]
    n = 13
    at = 0.0
    for k in range(n):
        t = k / (n - 1)
        waist = 1.0 - 0.42 * t ** 0.6
        hh = h / n * rng.uniform(0.75, 1.3)
        rr = r * waist * rng.uniform(0.95, 1.05)
        V._flow(b, x + rng.uniform(-0.03, 0.03), y + rng.uniform(-0.03, 0.03), z + at, rr * 1.05, rr * (0.93 if k < n - 1 else 0.70), hh + 0.12, tones[(k * 3 + seed) % 4], seed * 13 + k)
        at += hh


def roots(b, x, y, z, rng, n=6, top=2.6):
    """a tree's roots come down the back wall and feel out over the floor"""
    ms = [b.m("root", (0.34, 0.26, 0.18)), b.m("root2", (0.43, 0.34, 0.24)), b.m("root3", (0.27, 0.25, 0.16))]
    for k in range(n):
        u = rng.uniform(-1.3, 1.3)
        px, py = x + u * 0.7071, y - u * 0.7071
        ln = rng.uniform(1.0, 2.6)
        a = -math.pi * 0.75 + rng.uniform(-0.9, 0.9)
        # down the wall it wanders from crack to crack; thick ones fork halfway
        pts = []
        side = rng.uniform(-0.9, 0.9)
        rows = 7
        for j in range(rows):
            t = j / (rows - 1)
            s = side * (1 - t) ** 1.4 + rng.uniform(-0.22, 0.22) * (0 < j)
            out = 0.38 - 0.5 * t + rng.uniform(-0.05, 0.05)
            pts.append((px + s * 0.7071 + out, py - s * 0.7071 + out, z + top * rng.uniform(0.95, 1.1) * (1 - t) + 0.35 * t))
        r0 = rng.choice((0.05, 0.06, 0.08, 0.11, 0.16))
        if r0 > 0.07:
            f = pts[rng.randint(2, 3)]
            q = rng.choice((-1, 1)) * rng.uniform(0.5, 0.9)
            root(b, [f, (f[0] + q * 0.35, f[1] - q * 0.35, f[2] - 0.4), (f[0] + q * 0.6 - 0.12, f[1] - q * 0.6 - 0.12, z + 0.5), (f[0] + q * 0.7 - 0.4, f[1] - q * 0.7 - 0.4, z + 0.06),
                     (f[0] + q * 1.0 - 0.9, f[1] - q * 1.0 - 0.8, z + 0.05)], r0 * 0.6, ms[(k + 1) % 3])
        for j in range(1, 6):
            a += rng.uniform(-0.45, 0.45)
            px, py = px + math.cos(a) * ln / 5, py + math.sin(a) * ln / 5
            pts.append((px, py, z + 0.07 + 0.05 * rng.random()))
        root(b, pts, r0, ms[k % 3])


def frame(b, sh, t, z, m):
    """a timber prop frame across a passage: two posts, a cap, wedges (the miners' way)"""
    ax, ay, bx, by, w = sh[1:6]
    x, y = ax + (bx - ax) * t, ay + (by - ay) * t
    h = math.atan2(by - ay, bx - ax)
    nx, ny = -math.sin(h), math.cos(h)
    for s in (-1, 1):
        ob = b.cyl((x + nx * (w - 0.12) * s, y + ny * (w - 0.12) * s, z + 1.0), 0.10, 2.0, m, segs=8)
        ob.rotation_euler = (0.04 * s, 0.03, 0.0)
    b.box((x, y, z + 2.06), (w * 2 + 0.35, 0.2, 0.2), m, rot=h + math.pi / 2)


# ------------------------------------------------------------------ what people left
def left(b, what, x, y, z, rng):
    wood, cloth = b.m("oldwood", (0.36, 0.28, 0.20)), b.m("bedroll", (0.36, 0.32, 0.26))
    metal, rust = b.m("oldmetal", (0.36, 0.37, 0.38)), b.m("rust", (0.42, 0.24, 0.14))
    a = rng.uniform(-0.5, 0.9)
    if what == "bedroll":
        b.box((x, y, z + 0.06), (1.7, 0.6, 0.1), cloth, rot=a)
        b.box((x + math.cos(a) * 0.75, y + math.sin(a) * 0.75, z + 0.16), (0.32, 0.5, 0.14), b.m("pillow", (0.50, 0.44, 0.34)), rot=a)
        for k in range(8):
            q = k * math.tau / 8
            V._rock(b, x - 0.2 + math.cos(q) * 0.36, y - 1.05 + math.sin(q) * 0.36, z, 0.1, (0.28, 0.27, 0.25), 1200 + k)
        b.cyl((x - 0.2, y - 1.05, z + 0.03), 0.26, 0.02, b.m("ash", (0.16, 0.15, 0.15)), segs=12)
    elif what == "crate":
        ob = b.box((x, y, z + 0.24), (0.8, 0.55, 0.46), wood, rot=a)
        b.box((x, y, z + 0.40), (0.84, 0.59, 0.05), b.m("band", (0.26, 0.22, 0.18)), rot=a)
        ob = b.box((x - 0.62, y - 0.2, z + 0.10), (0.6, 0.45, 0.05), wood, rot=a + 0.7)
        ob.rotation_euler = (0.35, 0.0, a + 0.7)
    elif what == "picks":
        b.box((x, y, z + 0.2), (0.6, 0.45, 0.38), b.m("saltbox", (0.52, 0.46, 0.38)), rot=a)
        for k, d in enumerate((-0.45, 0.5)):
            ob = b.cyl((x + d, y + 0.1, z + 0.16), 0.03, 1.1, wood, segs=6)
            ob.rotation_euler = (math.radians(80), 0.0, a + k * 1.1)
            ob = b.box((x + d + math.sin(a + k) * 0.45, y - 0.35, z + 0.16), (0.55, 0.06, 0.07), rust, rot=a + k)
    elif what == "tin":
        b.box((x, y, z + 0.14), (0.46, 0.32, 0.26), b.m("tin", (0.46, 0.42, 0.24)), rot=a)
        b.box((x, y, z + 0.28), (0.48, 0.34, 0.03), rust, rot=a)
        V._rock(b, x + 0.5, y + 0.1, z, 0.2, (0.44, 0.44, 0.38), 77)
    elif what == "lantern":
        V._rock(b, x, y, z, 0.42, (0.80, 0.76, 0.73), 78, 0.8)
        b.cyl((x, y, z + 0.62), 0.12, 0.26, metal, segs=10)
        b.cyl((x, y, z + 0.80), 0.15, 0.05, rust, segs=10)
        for k in range(5):
            q = k * math.tau / 5 + 0.4
            b.cyl((x + math.cos(q) * 0.7, y + math.sin(q) * 0.7, z + 0.09), 0.05, 0.16, b.m("candle", (0.74, 0.70, 0.60)), segs=8)


# ------------------------------------------------------------------ all of it
def dress(b, p, L, fz, rng, on_floor):
    d = p["dress"]
    # (the shapes cave.py makes take these colours: a material is made once, by its name)
    stal, stal2 = b.m("stal", L["stal"]), b.m("stal2", L["stal2"])
    if L["fungus"]:
        b.m("fungcap", L["fungus"][0])
        b.m("fungpale", L["fungus"][1])
    block, chip = L["rock"]["block"], L["rock"]["chip"]
    for i, (x, y, r) in enumerate(d["pillars"]):
        pillar(b, x, y, fz(x, y) - 0.1, r, 3.4, L, rng, 70 + i)
        for k in range(3):
            q = rng.uniform(0, math.tau)
            V._flow(b, x + math.cos(q) * (r + 0.2), y + math.sin(q) * (r + 0.2), fz(x, y) - 0.05, 0.26, 0.05, rng.uniform(0.4, 1.1), stal2, 90 + i * 5 + k)
    for i, (x, y, h) in enumerate(d["spikes"]):
        for k in range(rng.randint(1, 3)):
            q = rng.uniform(0, math.tau)
            u, v, m = x + math.cos(q) * 0.36 * (k > 0), y + math.sin(q) * 0.36 * (k > 0), h * (1.0 if k == 0 else rng.uniform(0.3, 0.6))
            br = rng.random() < 0.25
            V._flow(b, u, v, fz(u, v) - 0.05, 0.30 * (0.6 + m * 0.4), 0.13 if br else 0.03, m * (0.55 if br else 1.0), stal if rng.random() < 0.6 else stal2, 300 + i * 4 + k)
    for i, (x, y, r) in enumerate(d["boulders"]):
        V._boulder(b, x, y, fz(x, y) - 0.1, r * 1.12, _dim(block, 0.88 if i % 2 else 0.8), 600 + i, rng.uniform(0.6, 0.85))
        for k in range(5):
            q = rng.uniform(0, math.tau)
            u, v = x + math.cos(q) * (r + 0.25), y + math.sin(q) * (r + 0.25)
            V._rock(b, u, v, fz(u, v), rng.uniform(0.07, 0.17), _dim(chip, 0.85), 650 + i * 8 + k)
    n = 0
    x0, y0, x1, y1 = p["body"]
    for k in range(900):
        x, y = rng.uniform(x0, x1), rng.uniform(5.0, y1)
        if n >= 150 or not on_floor(x, y, 0.12):
            continue
        if -min(cave_plan._inside(s, x, y) for s in p["shapes"]) > 1.4 and rng.random() < 0.75:
            continue
        n += 1
        V._rock(b, x, y, fz(x, y), rng.uniform(0.06, 0.22), _dim(chip, rng.uniform(0.7, 0.95)), 1400 + k)
    for sh in p.get("scree", []):
        for k in range(80):
            t = rng.random()
            x, y = sh[1] + (sh[3] - sh[1]) * t + rng.uniform(-1, 1), sh[2] + (sh[4] - sh[2]) * t + rng.uniform(-1, 1)
            if on_floor(x, y, 0.1):
                V._rock(b, x, y, fz(x, y), rng.uniform(0.05, 0.2), _dim(L["rock"]["scree"], rng.uniform(0.8, 1.05)), 2400 + k)
    # an old stake at the lip of the drop, with what is left of somebody's rope
    for e in p.get("drops", []):
        mx, my = (e[0] + e[2]) / 2, (e[1] + e[3]) / 2
        nx, ny = -(e[3] - e[1]), e[2] - e[0]
        ln = math.hypot(nx, ny)
        nx, ny = nx / ln, ny / ln
        if fz(mx + nx, my + ny) < fz(mx - nx, my - ny):
            nx, ny = -nx, -ny
        sx, sy = mx + nx * 0.7, my + ny * 0.7
        b.cyl((sx, sy, fz(sx, sy) + 0.25), 0.05, 0.5, b.m("rust", (0.42, 0.24, 0.14)), segs=8)
        ob = b.cyl((sx - nx * 0.35, sy - ny * 0.35, fz(sx, sy) + 0.06), 0.03, 0.8, b.m("oldrope", (0.55, 0.45, 0.28)), segs=6)
        ob.rotation_euler = (math.pi / 2, 0.0, math.atan2(ny, nx) + math.pi / 2)
    glow = L["fungus_glow"]
    for x, y, k, dy in d["fungus"]:
        if L["fungus"]:
            V._fungus(b, x, y, fz(x - 0.6, y - 0.6), k, rng)
        else:
            cubes(b, x - 0.45, y - 0.45, fz(x - 0.6, y - 0.6), L, int(x * 31 + y * 17), 0.75)
        b.lamps.append([round(x - 0.55, 2), round(y - 0.55, 2), round(dy + 1.0, 2), 0.7, *glow])
    for x, y, dy, sd in d["crystals"]:
        if L["crystal"]:
            cubes(b, x, y, fz(x, y), L, sd, 1.15)
        else:
            roots(b, x + 0.5, y + 0.5, fz(x, y), rng, 7)
            V._fungus(b, x + 0.5, y + 0.5, fz(x, y), 5, rng)
        b.lamps.append([round(x - 0.4, 2), round(y - 0.4, 2), round(dy + 0.9, 2), 0.85, *L["crystal_glow"]])
    if L["roots"]:
        for R in p["rooms"]:
            if min(R["r"]) > 2.4 and rng.random() < 0.75:
                q = math.pi / 4 + rng.uniform(-0.8, 0.8)
                x, y = R["c"][0] + math.cos(q) * (R["r"][0] - 0.1), R["c"][1] + math.sin(q) * (R["r"][1] - 0.1)
                roots(b, x, y, R["dy"], rng, rng.randint(4, 7))
    if L["timber"]:
        m = b.m("prop", (0.40, 0.31, 0.22))
        frame(b, p["shapes"][0], 0.55, 0.0, m)
        for sh in p["shapes"][1:]:
            ln = math.hypot(sh[3] - sh[1], sh[4] - sh[2]) if sh[0] == "s" else 0.0
            if ln > 3.0 and 0.9 < sh[5] < 1.3 and rng.random() < 0.5 and all(cave_plan._inside(w, (sh[1] + sh[3]) / 2, (sh[2] + sh[4]) / 2) > 0.5 for w in p.get("water", [])):
                frame(b, sh, 0.5, fz((sh[1] + sh[3]) / 2, (sh[2] + sh[4]) / 2), m)
    i = 0
    for kind, x, y in d["props"]:
        if kind == "heart":
            continue
        what = L["hidden"] if kind == "hidden" else L["leave"][i % len(L["leave"])]
        i += kind == "end"
        left(b, what, x, y, fz(x, y), rng)


def register(cid, p, land):
    lay(p, land)
    body = p["body"]
    ins = dict(T.INSIDE["town_cave"])
    for k in ("camp", "pit", "drops", "water", "scree", "squeeze", "deep", "crawl"):
        ins.pop(k, None)
    ins.update({k: p[k] for k in ("shapes", "blocks_c", "levels", "pit", "drops", "water", "scree", "squeeze", "deep", "crawl", "body") if k in p})
    c = [(body[0] + body[2]) / 2, (body[1] + body[3]) / 2]
    ins.update({"inner": body, "walls": body, "centre": c, "cut_size": [body[2] - body[0], body[3] - body[1]], "body_r": V.BODY_R, "rocks": V.out_solids(),
                "name": p["name"], "land": land, "seed": p["seed"], "size": p["size"], "rooms": p["rooms"], "props": p["dress"]["props"],
                "homes": p["dress"]["homes"], "drips": p["dress"]["drips"], "pools": [list(q) for q in V.POOLS],
                "glow": [LANDS[land]["fungus_glow"], LANDS[land]["crystal_glow"]], "crystal_dy": p["dress"]["crystals"][0][2] if p["dress"]["crystals"] else 0.0})
    T.INSIDE[cid] = ins
    T.KINDS[cid] = T.KINDS["town_cave"]


def main():
    out, cid, seed, size, land = sys.argv[1:6]
    part = sys.argv[6] if len(sys.argv) > 6 else ""
    p = cave_plan.Cave(seed, size).build()
    register(cid, p, land)
    os.makedirs(out, exist_ok=True)
    C.SS = T.SS
    sc = C.reset()
    C.use_gpu(sc)
    tmp = "/tmp/cave_gen_%d.exr" % os.getpid()
    for cut in (False, True):
        if part and part != ("cut" if cut else "out"):
            continue
        c = T.build_one(cid, sc, tmp, cut=cut)
        T.save_cell(c, out)
        print(cid, p["name"], "cut" if cut else "out", c["col"].shape, "edge", c["edge"], flush=True)


if __name__ == "__main__":
    main()
