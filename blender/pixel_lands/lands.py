"""What grows and lies in each of the planet's lands (12-31): trees, bushes, grasses, rocks and one or two landmarks a
land, drawn through the game's camera with the parts in kit.py.

  python3 blender/pixel_lands/lands.py <out dir> [land or piece ...]      cells (<piece>.npz) at the game's dot size
  FINE=1 python3 ...                                                      the same three times finer (<piece>.npz: col, anchor)
  python3 blender/pixel_lands/pack.py <cells dir>                         packs them into godot-game/game/pixel/lands

A piece = (id, land, dot size m, kind, sway, what it does to a body, build). Ids are the library's: another world's
land can use any of them (pixel/library/land_kits.gd says what grows where)."""
import math
import os
import random
import sys

import bpy
import numpy as np
from mathutils import Euler, Quaternion, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *  # noqa: E402,F403
from kit import C  # noqa: E402

V = Vector
TAU = math.tau


def lie(turn, *obs_from):
    """what was built along x is turned on the ground"""
    r = Quaternion((0, 0, 1), turn).to_matrix().to_4x4()
    for ob in bpy.data.objects:
        if ob.type == "MESH":
            ob.matrix_world = r @ ob.matrix_world


def log(p0, p1, r0, r1, m, seed, sag=0.12, n=11, knots=5):
    """a trunk that lies: never quite straight, thicker and thinner, stubs where its branches broke off"""
    r = random.Random(seed)
    a, b = V(p0), V(p1)
    side = V((-(b - a).y, (b - a).x, 0)).normalized()
    pts, rad = [], []
    for i in range(n):
        t = i / (n - 1)
        w = noise.noise(V((t * 2.3, seed, 0)))
        rad.append((r0 + (r1 - r0) * t) * (1 + 0.22 * noise.noise(V((t * 6.0, seed, 4)))))
        pts.append(a.lerp(b, t) + side * w * sag * 3.2 + V((0, 0, sag * noise.noise(V((t * 3.0, seed, 9))))))
    tube(pts, rad, m, 14, 0.30, seed)
    for i in range(knots):
        k = r.randrange(1, n - 1)
        d = V((r.uniform(-.4, .6), r.uniform(-1, 1), r.uniform(0.2, 1.0))).normalized()
        tube([pts[k], pts[k] + d * rad[k] * 1.4, pts[k] + d * (rad[k] * 1.4 + r.uniform(.15, .6))], [rad[k] * .42, rad[k] * .3, rad[k] * .16], m, 6)
    return pts


def greens(tag, *cols, **k):
    return [paint("%s%d" % (tag, i), c, belly=tuple(x * 0.55 for x in c), **k) for i, c in enumerate(cols)]


# ================================================================== stone desert
def de_ironwood():
    r = random.Random(3)
    bark = paint("ibark", (0.36, 0.30, 0.26), stretch=(3, 3, 0.6))
    g = greens("iw", (0.30, 0.35, 0.22), (0.39, 0.43, 0.26), (0.48, 0.50, 0.32), mottle=0.12, ao=0.4)
    tips = []
    for k in range(3):
        a = k * 2.1 + 0.4
        branches(r, (math.cos(a) * 0.12, math.sin(a) * 0.12, -0.1), (math.cos(a) * 0.7, math.sin(a) * 0.7, 1.0), 1.9, 0.20, 1, bark, 0.8, 0.25, 3, 0.3, tips=tips)
    for i, (p, d, l) in enumerate(tips):
        crown(p + V((0, 0, 0.15)), (r.uniform(1.7, 2.4), r.uniform(1.6, 2.2), r.uniform(0.9, 1.3)), g, 40 + i, 26, 0.17, low=-0.25)


def de_stack():
    m = paint("dstack", (0.72, 0.50, 0.36), beds=(2.6, [(0.76, 0.54, 0.38), (0.66, 0.44, 0.32), (0.82, 0.62, 0.45), (0.70, 0.47, 0.33), (0.60, 0.40, 0.31)], 0.5), mottle=0.12, ao_m=1.0, top=((0.86, 0.67, 0.47), 0.5))
    spire((-0.5, 0.2, 0), 6.4, 1.9, 1.25, m, 4, beds=0.17, rough=0.5)
    spire((1.7, -0.5, 0), 3.9, 1.35, 0.9, m, 9, beds=0.16, rough=0.5)
    rock((-2.4, -0.9, 0), (1.7, 1.3, 1.2), m, 5)
    rock((0.7, -2.0, 0), (1.2, 1.0, 0.8), m, 8)
    rock((3.1, -1.2, 0), (0.8, 0.7, 0.6), m, 12)


def de_creosote():
    r = random.Random(8)
    st = paint("crst", (0.36, 0.28, 0.22))
    g = greens("cr", (0.35, 0.38, 0.18), (0.47, 0.49, 0.23), (0.60, 0.60, 0.29), mottle=0.1, ao=0.3)
    tips = []
    for k in range(9):
        a = k * 0.7 + r.uniform(-0.2, 0.2)
        branches(r, (math.cos(a) * 0.1, math.sin(a) * 0.1, 0), (math.cos(a) * 0.75, math.sin(a) * 0.75, 1), 0.62, 0.028, 1, st, 0.5, 0.35, 2, 0.25, 5, tips, 0.012)
    for i, (p, d, l) in enumerate(tips):
        crown(p, (0.36, 0.36, 0.24), g, 200 + i, 9, 0.3)
    yf = paint("cryf", (0.93, 0.78, 0.26), mottle=0, ao=0)
    for p, d, l in tips[::2]:
        ball(p + V((0, -0.05, 0.13)), (0.07, 0.07, 0.07), yf, 1)


# ================================================================== dunes
def dn_marram():
    r = random.Random(5)
    m = paint("mar", (0.46, 0.44, 0.24), grad=((0.83, 0.74, 0.45), 0.85), mottle=0.1, ao=0.35)
    hd = paint("marh", (0.88, 0.78, 0.55), mottle=0.08, ao=0)
    tuft(r, (0, 0, 0), 105, 0.34, 1.05, 0.045, 0.75, m, (hd, 0.06, 0.24, 0.13))
    tuft(r, (0.42, -0.14, 0), 45, 0.17, 0.7, 0.04, 0.9, m)


def dn_ring():
    r = random.Random(6)
    m = paint("spx", (0.47, 0.45, 0.25), grad=((0.80, 0.70, 0.42), 0.5), mottle=0.12, ao=0.4)
    for k in range(17):
        a = TAU * k / 17 + r.uniform(-0.1, 0.1)
        if 1.2 < a < 1.7:
            continue
        q = 1.0 + r.uniform(-0.12, 0.12)
        tuft(r, (math.cos(a) * q, math.sin(a) * q * 0.9, 0), 30, 0.17, r.uniform(0.42, 0.62), 0.04, 0.9, m)


def dn_tamarisk():
    r = random.Random(11)
    sand = paint("tsand", (0.90, 0.72, 0.47), mottle=0.05, scale=1.2, ao=0.25)
    ball((0, 0, -0.35), (4.4, 3.8, 1.9), sand, 4)
    st = paint("tst", (0.42, 0.30, 0.24))
    g = greens("tm", (0.41, 0.44, 0.33), (0.52, 0.54, 0.41), (0.63, 0.62, 0.48), mottle=0.1, ao=0.4)
    pk = paint("tpk", (0.82, 0.58, 0.60), mottle=0.12, ao=0.2)
    tips = []
    for k in range(7):
        a = k * 0.9
        branches(r, (math.cos(a) * 0.5, math.sin(a) * 0.45, 0.45), (math.cos(a) * 0.6, math.sin(a) * 0.6, 1), 0.8, 0.06, 1, st, 0.6, 0.3, 3, 0.3, 5, tips, 0.02)
    for i, (p, d, l) in enumerate(tips):
        crown(p, (0.85, 0.8, 0.65), g + ([pk] if i % 3 == 0 else []), 300 + i, 16, 0.24)


def dn_saxaul():
    r = random.Random(23)
    bark = paint("sbark", (0.62, 0.54, 0.45), stretch=(3, 3, 0.5), mottle=0.2)
    g = greens("sx", (0.45, 0.47, 0.30), (0.58, 0.58, 0.38), mottle=0.1, ao=0.35)
    tips = []
    branches(r, (0, 0, -0.1), (0.55, 0.1, 1), 1.35, 0.24, 2, bark, 0.85, 0.2, 3, 0.45, 8, tips)
    branches(r, (-0.1, 0, -0.1), (-0.8, -0.2, 0.8), 1.1, 0.17, 1, bark, 0.85, 0.25, 3, 0.45, 8, tips)
    lv = Leaves()
    for p, d, l in tips:
        for j in range(26):
            o = V((r.uniform(-1, 1), r.uniform(-1, 1), 0))
            lv.blade(p + V((r.uniform(-.12, .12), r.uniform(-.12, .12), 0)), o, r.uniform(0.35, 0.65), 0.05, 1.0, r.uniform(0.1, 1.2), 4)
    lv.done(g[1])


def dn_ventifact():
    m = paint("vent", (0.78, 0.61, 0.43), mottle=0.12, scale=1.4, ao_m=0.8, top=((0.93, 0.76, 0.52), 0.35), beds=(1.7, [(0.80, 0.63, 0.45), (0.70, 0.52, 0.37), (0.86, 0.70, 0.50)], 0.6))
    rock((0, 0, 0), (2.7, 1.5, 1.7), m, 31, cuts=7, turn=0.5, rough=0.22)
    rock((1.6, -0.7, 0), (1.2, 0.7, 0.8), m, 33, cuts=6, turn=0.6)
    rock((-1.4, -0.8, 0), (0.8, 0.5, 0.4), m, 34, cuts=5, turn=0.4)


def dn_ribs():
    r = random.Random(2)
    b = paint("bone", (0.86, 0.80, 0.68), mottle=0.12, scale=3.0, ao=0.4, stretch=(1, 1, 0.4))
    s = paint("bsand", (0.90, 0.72, 0.47), mottle=0.05, ao=0.2)
    for i in range(9):
        t = i / 8.0
        x = -3.6 + 7.2 * t
        H = 2.3 * math.sin(math.pi * (0.16 + 0.68 * t)) * r.uniform(0.85, 1.05)
        W = 1.35 * math.sin(math.pi * (0.2 + 0.6 * t))
        for sd in (-1, 1):
            broken = r.random() < 0.22
            pts = []
            n = 9
            for k in range(n if not broken else 5):
                u = k / (n - 1)
                a = u * 2.35
                pts.append((x + 0.45 * u, sd * W * math.sin(a) ** 0.8 if a < math.pi else 0, H * (1 - math.cos(a)) * 0.56 - 0.3 + 0.0))
            tube(pts, [0.12 * (1 - 0.6 * k / n) for k in range(len(pts))], b, 7)
        ball((x, 0, -0.02), (0.52, 0.34, 0.36), b, 2)
    rock((4.75, 0.0, 0), (1.7, 1.0, 1.1), b, 44, cuts=5, rough=0.3)
    ball((0, 0.2, -0.33), (8.4, 2.0, 0.8), s, 3)


# ================================================================== salt
def sl_crystals():
    r = random.Random(4)
    ms = [paint("halw", (0.88, 0.89, 0.92), mottle=0.06, ao=0.5), paint("halp", (0.90, 0.76, 0.76), mottle=0.08, ao=0.5), paint("halb", (0.72, 0.80, 0.87), mottle=0.06, ao=0.5)]
    for i in range(34):
        a = r.uniform(0, TAU)
        q = 0.85 * math.sqrt(r.random())
        s = (0.62 - 0.45 * q) * r.uniform(0.6, 1.2)
        cube((math.cos(a) * q, math.sin(a) * q * 0.8, s * 0.34), (s, s, s * r.uniform(0.9, 1.7)), ms[r.choice([0, 0, 1, 2])], (r.uniform(-.35, .35), r.uniform(-.35, .35), r.uniform(0, 1.5)))


def sl_tower():
    m = paint("tufa", (0.83, 0.80, 0.75), mottle=0.14, scale=2.4, ao=0.65, ao_m=0.7, top=((0.95, 0.94, 0.93), 0.6), beds=(1.5, [(0.84, 0.81, 0.76), (0.76, 0.70, 0.66), (0.89, 0.86, 0.82)], 0.8))
    for x, y, h, r0, s in ((0, 0, 4.7, 0.95, 3), (1.25, -0.4, 2.9, 0.7, 6), (-1.15, -0.2, 2.1, 0.62, 8), (0.4, -1.2, 1.1, 0.5, 13)):
        spire((x, y, 0), h, r0, r0 * 0.45, m, s, beds=0.22, rough=0.9, segs=16)
    ball((0, -0.2, -0.3), (4.4, 3.4, 0.85), m, 4)


def sl_samphire():
    r = random.Random(9)
    ms = [paint("sa0", (0.60, 0.25, 0.25), mottle=0.12, ao=0.4), paint("sa1", (0.76, 0.36, 0.32), mottle=0.1, ao=0.3), paint("sa2", (0.55, 0.52, 0.30), mottle=0.1, ao=0.3)]
    for i in range(80):
        a = r.uniform(0, TAU)
        q = 0.62 * math.sqrt(r.random())
        h = r.uniform(0.16, 0.36) * (1.2 - q)
        b = V((math.cos(a) * q, math.sin(a) * q * 0.85, 0))
        e = b + V((r.uniform(-.1, .1), r.uniform(-.1, .1), h))
        tube([b, (b + e) / 2 + V((0, 0, 0.02)), e], [0.032, 0.036, 0.022], ms[r.choice([0, 1, 1, 2])], 5)


def sl_plates():
    r = random.Random(12)
    m = paint("crst", (0.86, 0.85, 0.84), mottle=0.08, ao=0.55, spots=((0.82, 0.70, 0.68), 1.4, 0.4))
    for i in range(12):
        a = r.uniform(0, TAU)
        q = r.uniform(0.2, 1.3)
        rock((math.cos(a) * q, math.sin(a) * q * 0.8, 0), (r.uniform(0.7, 1.3), r.uniform(0.5, 0.9), 0.16), m, 60 + i, cuts=4, turn=r.uniform(0, 3), sit=0.3, sub=3)
    for i in range(7):
        a = r.uniform(-0.6, 0.6)
        cube((-1.2 + i * 0.4, 0.1 * math.sin(i * 1.7), 0.14), (0.55, 0.07, r.uniform(0.35, 0.65)), m, (r.uniform(-.7, -.2), r.uniform(-.2, .2), a))


def sl_deadtree():
    r = random.Random(17)
    b = paint("sdt", (0.70, 0.64, 0.58), mottle=0.18, stretch=(3, 3, 0.5), ao=0.5, top=((0.95, 0.94, 0.92), 0.7))
    branches(r, (0, 0, -0.1), (0.15, 0, 1), 1.7, 0.19, 3, b, 0.7, 0.2, 3, 0.3, 8, None, 0.02)
    c = paint("sdc", (0.92, 0.91, 0.90), mottle=0.06, ao=0.4)
    ball((0, 0, -0.1), (1.4, 1.2, 0.45), c, 3)


# ================================================================== red canyon
RED = [(0.70, 0.35, 0.23), (0.62, 0.28, 0.19), (0.78, 0.45, 0.30), (0.66, 0.31, 0.21), (0.84, 0.58, 0.42), (0.56, 0.25, 0.18)]


def red(tag, per=3.4, wob=0.35, **k):
    return paint(tag, RED[0], beds=(per, RED, wob), mottle=0.14, ao_m=1.1, ao=0.6, top=((0.80, 0.44, 0.29), 0.35), **k)


def cn_pinnacle():
    m = red("cpin")
    spire((0, 0, 0), 14.5, 2.5, 1.1, m, 5, beds=0.13, rough=0.55, segs=22, rings=70, waist=(0.78, 0.28))
    spire((3.0, -0.9, 0), 7.8, 1.7, 0.8, m, 11, beds=0.14, rough=0.55, segs=18, rings=44)
    for i, (x, y, s) in enumerate(((-2.9, -1.1, 1.7), (1.2, -2.8, 1.4), (4.9, -1.9, 1.1), (-1.0, -3.0, 0.9))):
        rock((x, y, 0), (s * 1.3, s, s * 0.8), m, 70 + i)


def cn_boulders():
    m = red("cbol", 2.2, 0.8)
    rock((0, 0, 0), (2.9, 2.3, 2.2), m, 81, rough=0.2)
    rock((2.0, -0.7, 0), (1.5, 1.2, 1.1), m, 82)
    rock((-1.7, -1.0, 0), (1.1, 0.9, 0.7), m, 83)
    rock((0.7, -1.6, 0), (0.6, 0.5, 0.35), m, 84)


def cn_ledge():
    m = red("cled", 1.9, 0.25)
    r = random.Random(3)
    z = 0.0
    for i in range(5):
        w = 4.4 - i * 0.62
        h = r.uniform(0.42, 0.7)
        rock((r.uniform(-.2, .3) + i * 0.16, 0.3 + i * 0.16, z), (w * r.uniform(0.95, 1.08), w * 0.52, h * 1.5), m, 90 + i, cuts=6, sit=0.12, rough=0.22)
        z += h * 0.8
    for i in range(5):
        rock((r.uniform(-2.6, 2.4), r.uniform(-1.9, -1.4), 0), (r.uniform(.5, .9), r.uniform(.4, .7), r.uniform(.3, .5)), m, 100 + i, sub=3)


def cn_juniper():
    r = random.Random(29)
    bark = paint("jb", (0.50, 0.37, 0.29), mottle=0.24, stretch=(5, 5, 0.5), scale=3.0)
    g = greens("jn", (0.22, 0.30, 0.22), (0.30, 0.38, 0.27), (0.39, 0.46, 0.33), mottle=0.12, ao=0.45)
    berry = paint("jbe", (0.40, 0.45, 0.60), mottle=0, ao=0)
    tips = []
    branches(r, (0, 0, -0.1), (-0.45, 0.1, 1), 2.0, 0.33, 1, bark, 0.8, 0.3, 4, 0.4, 9, tips)
    branches(r, (0.1, 0, 0.2), (0.9, -0.3, 0.8), 1.4, 0.19, 1, bark, 0.8, 0.35, 2, 0.4, 8, tips)
    for i, (p, d, l) in enumerate(tips):
        s = r.uniform(1.4, 2.0)
        crown(p + V((0, 0, 0.2)), (s, s * 0.95, s * 0.75), g, 400 + i, 32, 0.17)
        ball(p + V((r.uniform(-.4, .4), -s * 0.42, 0.25)), (0.1, 0.1, 0.1), berry, 1)


def cn_redbrush():
    r = random.Random(14)
    st = paint("rbst", (0.52, 0.22, 0.17))
    g = greens("rb", (0.42, 0.44, 0.28), (0.55, 0.55, 0.35), mottle=0.1, ao=0.35)
    fl = paint("rbf", (0.93, 0.70, 0.25), mottle=0, ao=0.1)
    tips = []
    for k in range(10):
        a = k * 0.63
        branches(r, (math.cos(a) * 0.08, math.sin(a) * 0.08, 0), (math.cos(a) * 0.8, math.sin(a) * 0.8, 1), 0.5, 0.024, 1, st, 0.5, 0.4, 2, 0.2, 5, tips, 0.012)
    for i, (p, d, l) in enumerate(tips):
        crown(p, (0.26, 0.26, 0.2), g, 430 + i, 7, 0.35)
        if i % 2:
            ball(p + V((0, -0.04, 0.12)), (0.09, 0.09, 0.07), fl, 1)


def cn_sotol():
    r = random.Random(15)
    m = paint("sot", (0.36, 0.42, 0.30), grad=((0.62, 0.62, 0.42), 1.0), mottle=0.1, ao=0.4)
    st = paint("sots", (0.58, 0.40, 0.26))
    fl = paint("sotf", (0.86, 0.72, 0.46), mottle=0.15, ao=0.3)
    L = Leaves()
    for i in range(120):
        a = r.uniform(0, TAU)
        L.blade((math.cos(a) * 0.06, math.sin(a) * 0.06, 0.22), (math.cos(a), math.sin(a), 0), r.uniform(0.6, 0.95), 0.05, 0.35, r.uniform(-0.15, 1.45), 4, tip=0.6)
    L.done(m)
    tube([(0, 0, 0.2), (0.04, 0, 1.5), (0.1, 0, 3.1)], [0.045, 0.035, 0.02], st, 6)
    for i in range(16):
        t = i / 15
        ball((0.06 + 0.05 * t, 0, 1.7 + 1.45 * t), (0.2 * (1.1 - t) + 0.06, 0.2 * (1.1 - t) + 0.06, 0.16), fl, 1)


# ================================================================== highlands
def hi_tor():
    m = paint("tor", (0.55, 0.54, 0.52), mottle=0.16, scale=1.5, ao=0.65, ao_m=0.9, spots=((0.66, 0.67, 0.50), 2.2, 0.55), top=((0.42, 0.45, 0.28), 0.35))
    r = random.Random(8)
    z = 0.0
    for i, (w, h) in enumerate(((3.9, 1.2), (3.4, 1.0), (3.6, 0.9), (2.5, 0.95), (1.9, 0.8))):
        rock((r.uniform(-.25, .25), 0.2, z), (w, w * 0.72, h * 1.45), m, 120 + i, cuts=8, sit=0.12, rough=0.16, turn=r.uniform(-.3, .3))
        z += h * 0.86
    rock((2.7, -0.6, 0), (1.9, 1.4, 1.5), m, 130)
    rock((-2.4, -1.0, 0), (1.3, 1.1, 0.8), m, 131)


def hi_lichen():
    m = paint("lic", (0.50, 0.50, 0.50), mottle=0.15, scale=1.8, ao=0.6, spots=((0.78, 0.60, 0.28), 2.6, 0.32), top=((0.62, 0.66, 0.52), 0.55))
    rock((0, 0, 0), (2.2, 1.7, 1.6), m, 141)
    rock((1.4, -0.7, 0), (1.0, 0.8, 0.7), m, 142)
    rock((-1.2, -0.6, 0), (0.7, 0.6, 0.45), m, 143)


def hi_rowan():
    """a small tree the wind has laid over, its berries red"""
    r = random.Random(31)
    bark = paint("rob", (0.40, 0.37, 0.35), mottle=0.18, stretch=(3, 3, 0.6))
    g = greens("ro", (0.28, 0.35, 0.18), (0.38, 0.44, 0.22), (0.49, 0.53, 0.28), mottle=0.1, ao=0.45)
    be = paint("robe", (0.80, 0.24, 0.13), mottle=0, ao=0.1)
    pts = [(0, 0, -0.1), (0.15, 0, 0.9), (0.55, 0, 1.8), (1.2, 0, 2.6), (2.0, 0, 3.1)]
    tube(pts, [0.21, 0.17, 0.14, 0.10, 0.06], bark, 8)
    tube([(0.45, 0, 1.6), (0.9, -0.5, 2.3), (1.5, -0.7, 2.7)], [0.09, 0.07, 0.04], bark, 6)
    tube([(0.3, 0, 1.3), (0.4, 0.5, 2.1), (0.9, 0.8, 2.9)], [0.09, 0.07, 0.04], bark, 6)
    for i, (x, y, z, s) in enumerate(((0.6, 0.1, 2.9, 1.9), (1.5, -0.3, 3.3, 2.2), (2.5, 0.0, 3.3, 1.9), (1.4, 0.7, 3.3, 1.8), (3.2, -0.1, 3.0, 1.2), (1.9, -0.8, 2.8, 1.5))):
        crown((x, y, z), (s * 1.15, s, s * 0.62), g, 440 + i, 34, 0.15, low=-0.3)
        for k in range(5):
            ball((x + r.uniform(-.5, .5) * s, y - s * 0.42, z + r.uniform(-.2, .15) * s), (0.17, 0.17, 0.13), be, 1)


def hi_heather():
    r = random.Random(33)
    g = greens("he", (0.27, 0.28, 0.18), (0.38, 0.33, 0.27), mottle=0.1, ao=0.4)
    pk = [paint("hp0", (0.60, 0.36, 0.52), mottle=0.12, ao=0.25), paint("hp1", (0.73, 0.49, 0.65), mottle=0.1, ao=0.15)]
    for i in range(6):
        a = i * 1.05
        q = 0.0 if i == 0 else 0.42
        crown((math.cos(a) * q, math.sin(a) * q * 0.8, 0.16), (0.72, 0.66, 0.5), g + pk, 450 + i, 34, 0.17)


def hi_tussock():
    r = random.Random(35)
    m = paint("tus", (0.40, 0.38, 0.22), grad=((0.80, 0.70, 0.44), 0.62), mottle=0.1, ao=0.4)
    tuft(r, (0, 0, 0.02), 120, 0.22, 0.78, 0.04, 1.35, m)
    tuft(r, (0.5, 0.12, 0), 60, 0.14, 0.55, 0.035, 1.3, m)


def hi_gorse():
    r = random.Random(36)
    g = greens("go", (0.20, 0.27, 0.15), (0.29, 0.36, 0.19), mottle=0.12, ao=0.5)
    y = paint("goy", (0.93, 0.76, 0.20), mottle=0.1, ao=0.15)
    for i, (x, yy, s) in enumerate(((0, 0, 1.25), (0.75, -0.1, 0.95), (-0.7, -0.15, 0.9), (0.2, -0.5, 0.8))):
        crown((x, yy, s * 0.36), (s, s * 0.95, s * 0.95), g + [y], 470 + i, 60, 0.13)


# ================================================================== forest
def broad(tag, H, cols, seed, w, masses, trunk_r, bark, clumps=46, clump=0.13, moss=True):
    r = random.Random(seed)
    b = paint(tag + "bark", bark, mottle=0.22, stretch=(4, 4, 0.5), scale=2.0, spots=((0.36, 0.42, 0.22), 1.6, 0.35) if moss else None)
    g = greens(tag, *cols, mottle=0.12, scale=1.6, ao=0.5, ao_m=1.0)
    tube([(0, 0, -0.2), (0.05, 0, H * 0.2), (0.12, 0, H * 0.42), (0.05, 0, H * 0.66)], [trunk_r, trunk_r * 0.78, trunk_r * 0.6, trunk_r * 0.3], b, 12, 0.18, seed, (5, trunk_r * 0.9, H * 0.10))
    for i in range(masses):
        if i == 0:
            c, s = V((0, 0, H * 0.80)), w * 0.62
        else:
            ring = 0 if i <= (masses - 1) // 2 else 1
            n = (masses - 1) // 2 if ring == 0 else masses - 1 - (masses - 1) // 2
            a = TAU * i / n + ring * 0.6 + r.uniform(-.25, .25)
            q = w * (0.30 if ring == 0 else 0.24)
            c = V((math.cos(a) * q, math.sin(a) * q, H * (0.54 if ring == 0 else 0.69) + r.uniform(-.03, .03) * H))
            s = w * r.uniform(0.42, 0.54)
            tube([(0.08, 0, H * 0.34), c * 0.6 + V((0, 0, c.z * 0.34)), c], [trunk_r * 0.34, trunk_r * 0.2, trunk_r * 0.1], b, 6)
        crown(c, (s, s * 0.96, s * 0.72), g, seed * 10 + i, clumps, clump, 0.28)


def fo_oak():
    broad("oak", 16.5, ((0.20, 0.28, 0.13), (0.28, 0.37, 0.16), (0.38, 0.47, 0.20), (0.47, 0.54, 0.25)), 3, 12.5, 10, 0.62, (0.36, 0.30, 0.25), 52, 0.15)


def fo_rust():
    broad("rus", 13.0, ((0.42, 0.22, 0.11), (0.58, 0.31, 0.13), (0.72, 0.43, 0.17), (0.82, 0.56, 0.24)), 5, 8.6, 8, 0.36, (0.40, 0.35, 0.31), 46, 0.16)


def fo_fir():
    """a tall narrow fir, its sprays drooping in steps"""
    r = random.Random(7)
    H = 24.0
    b = paint("firb", (0.32, 0.25, 0.21), mottle=0.2, stretch=(3, 3, 0.4))
    g = greens("fir", (0.13, 0.21, 0.17), (0.18, 0.28, 0.21), (0.26, 0.37, 0.27), mottle=0.12, ao=0.5, ao_m=0.8)
    tube([(0, 0, -0.2), (0, 0, H * 0.5), (0, 0, H * 0.96)], [0.42, 0.25, 0.05], b, 10, 0.1, 2, (5, 0.3, 1.2))
    core = paint("firc", (0.08, 0.13, 0.11), mottle=0.05, ao=0.3)
    tube([(0, 0, 2.4), (0, 0, H * 0.5), (0, 0, H - 0.6)], [1.5, 0.95, 0.1], core, 14, 0.2, 1)
    z = 2.2
    while z < H - 0.7:
        t = (z - 2.2) / (H - 2.2)
        R = 3.0 * (1 - t) ** 0.85 + 0.25
        n = max(5, int(10 * (1 - t) + 4))
        ph = r.uniform(0, TAU)
        for i in range(n):
            a = ph + TAU * i / n + r.uniform(-.2, .2)
            Lh = R * r.uniform(0.82, 1.1)
            d = V((math.cos(a), math.sin(a), 0))
            for j in range(3):
                u = (0.42, 0.72, 0.98)[j]
                s = Lh * (0.52, 0.46, 0.30)[j]
                c = d * Lh * u + V((r.uniform(-.1, .1), r.uniform(-.1, .1), z - 0.42 * Lh * u * u))
                q = lump((0, 0, 0), (s * 1.35, s * 1.0, max(0.3, s * 0.42)), g[min(2, j + r.randrange(2))], r.randrange(9999), 0.35, 1.8, 2, 0.12)
                q.location = c
                q.rotation_euler = (0, 0.5 + 0.25 * j, a)
        z += 1.12 * (0.72 + 0.28 * (1 - t))


def fo_sapling():
    r = random.Random(12)
    b = paint("sapb", (0.42, 0.36, 0.30))
    g = greens("sap", (0.28, 0.38, 0.16), (0.39, 0.50, 0.21), (0.51, 0.60, 0.29), mottle=0.1, ao=0.4)
    tips = []
    branches(r, (0, 0, 0), (0.08, 0, 1), 1.3, 0.055, 2, b, 0.55, 0.45, 3, 0.15, 6, tips, 0.012)
    for i, (p, d, l) in enumerate(tips):
        crown(p, (0.72, 0.7, 0.55), g, 500 + i, 18, 0.22)


def fo_hazel():
    r = random.Random(13)
    b = paint("hazb", (0.38, 0.31, 0.25))
    g = greens("haz", (0.21, 0.30, 0.13), (0.31, 0.41, 0.17), (0.43, 0.52, 0.23), mottle=0.12, ao=0.5)
    for k in range(7):
        a = k * 0.9
        tube([(math.cos(a) * 0.1, math.sin(a) * 0.1, 0), (math.cos(a) * 0.4, math.sin(a) * 0.4, 0.9), (math.cos(a) * 0.9, math.sin(a) * 0.8, 1.7)], [0.05, 0.04, 0.02], b, 5)
    for i, (x, y, z, s) in enumerate(((0, 0, 1.9, 1.7), (0.9, -0.1, 1.45, 1.4), (-0.95, -0.1, 1.5, 1.4), (0.1, -0.8, 1.15, 1.35), (0.2, 0.8, 1.5, 1.3), (0.75, -0.75, 0.75, 1.0), (-0.75, -0.7, 0.75, 1.0))):
        crown((x, y, z), (s, s * 0.95, s * 0.78), g, 520 + i, 34, 0.17)


def fo_windfall():
    """a fallen trunk with its root plate up, moss along its back, small ferns under it"""
    r = random.Random(21)
    b = paint("wfb", (0.37, 0.28, 0.22), mottle=0.24, stretch=(0.5, 3, 3), scale=2.4, top=((0.38, 0.47, 0.20), 0.9), ao=0.6)
    e = paint("wfe", (0.34, 0.25, 0.19), mottle=0.25, scale=3)
    f = paint("wff", (0.25, 0.36, 0.15), grad=((0.45, 0.57, 0.25), 0.6), mottle=0.1, ao=0.3)
    log((-3.2, 0, 0.50), (4.2, -0.1, 0.28), 0.50, 0.20, b, 4, 0.16, 12, 7)
    rock((-3.45, 0, 0), (0.7, 2.3, 2.1), e, 150, cuts=3, rough=0.35, sit=0.12)
    for i in range(11):
        a = r.uniform(0, TAU)
        s = V((-3.55, math.cos(a) * 0.7, 0.95 + math.sin(a) * 0.65))
        q = s + V((r.uniform(-.7, -.1), math.cos(a) * r.uniform(.5, .9), math.sin(a) * r.uniform(.4, .8)))
        tube([s, (s + q) / 2 + V((0, 0, .1)), q], [0.09, 0.06, 0.02], e, 5)
    for k in range(5):
        L = Leaves()
        x = r.uniform(-2.4, 3.2)
        for i in range(8):
            a = r.uniform(0, TAU)
            L.frond((x, -0.6, 0), (math.cos(a), math.sin(a), 0), r.uniform(.4, .65), 0.2, 0.8, r.uniform(.6, 1.1), 9)
        L.done(f)
    lie(0.30)


def fern(L, r, c, n, l, w, rise=(0.55, 1.15), pairs=16, droop=0.95):
    ph = r.uniform(0, TAU)
    for i in range(n):
        a = ph + TAU * i / n + r.uniform(-.25, .25)
        L.frond(V(c) + V((math.cos(a) * 0.04, math.sin(a) * 0.04, 0)), (math.cos(a), math.sin(a), 0), l * r.uniform(.75, 1.1), w, droop, r.uniform(*rise), pairs)


def fo_bracken():
    r = random.Random(24)
    m = paint("brk", (0.24, 0.34, 0.14), grad=((0.47, 0.57, 0.25), 0.8), mottle=0.12, ao=0.4)
    m2 = paint("brk2", (0.50, 0.40, 0.18), grad=((0.66, 0.52, 0.25), 0.7), mottle=0.12, ao=0.3)
    L, L2 = Leaves(), Leaves()
    for c, n, l in (((0, 0, 0), 11, 1.15), ((0.75, -0.2, 0), 9, 0.95), ((-0.7, -0.1, 0), 9, 0.9), ((0.1, 0.6, 0), 8, 0.9)):
        fern(L, r, c, n, l, 0.42)
    fern(L2, r, (0.3, -0.5, 0), 5, 0.7, 0.32)
    L.done(m)
    L2.done(m2)


def fo_mossrock():
    m = paint("mrk", (0.44, 0.44, 0.42), mottle=0.16, scale=1.6, ao=0.65, top=((0.36, 0.46, 0.19), 0.95))
    f = paint("mrf", (0.26, 0.37, 0.15), grad=((0.47, 0.58, 0.26), 0.6), ao=0.3)
    rock((0, 0, 0), (2.6, 2.0, 2.0), m, 161, rough=0.2)
    rock((1.6, -0.6, 0), (1.3, 1.0, 0.9), m, 162)
    rock((-1.5, -0.7, 0), (0.9, 0.8, 0.6), m, 163)
    L = Leaves()
    r = random.Random(4)
    fern(L, r, (0.9, -1.15, 0), 8, 0.55, 0.24, pairs=9)
    fern(L, r, (-0.7, -1.2, 0), 7, 0.5, 0.22, pairs=9)
    L.done(f)


# ================================================================== grassland
def gr_umbrella():
    """the flat-topped tree of the open plain"""
    r = random.Random(41)
    b = paint("umb", (0.40, 0.31, 0.24), mottle=0.2, stretch=(3, 3, 0.5))
    g = greens("um", (0.27, 0.32, 0.13), (0.37, 0.42, 0.17), (0.49, 0.52, 0.23), mottle=0.12, ao=0.5, ao_m=0.8)
    tube([(0, 0, -0.1), (0.15, 0, 1.6), (0.05, 0, 3.2)], [0.42, 0.30, 0.24], b, 10, 0.2, 3, (4, 0.25, 0.8))
    for i in range(8):
        a = TAU * i / 8 + r.uniform(-.2, .2)
        R = r.uniform(2.6, 4.0)
        e = V((math.cos(a) * R, math.sin(a) * R, 6.6 + r.uniform(-.35, .25)))
        tube([(0.05, 0, 3.0), (math.cos(a) * R * 0.38, math.sin(a) * R * 0.38, 4.9), e], [0.17, 0.12, 0.05], b, 6)
        s = r.uniform(3.2, 4.0)
        crown(e + V((0, 0, 0.35)), (s, s * 0.95, 1.25), g, 540 + i, 46, 0.12, low=-0.12, flat=0.5)
    crown((0, 0, 7.35), (4.6, 4.4, 1.35), g, 560, 60, 0.11, low=-0.12, flat=0.5)


def gr_baobab():
    r = random.Random(43)
    b = paint("bao", (0.56, 0.47, 0.41), mottle=0.16, stretch=(2.5, 2.5, 0.35), scale=1.4, ao=0.55, ao_m=1.2)
    g = greens("ba", (0.29, 0.36, 0.16), (0.40, 0.46, 0.21), (0.51, 0.55, 0.28), mottle=0.1, ao=0.4)
    tube([(0, 0, -0.2), (0.0, 0, 1.5), (0.05, 0, 4.0), (0.05, 0, 6.4), (0, 0, 7.4)], [1.55, 1.62, 1.55, 1.2, 0.85], b, 18, 0.22, 7, (6, 0.55, 1.6))
    tips = []
    for i in range(8):
        a = TAU * i / 8 + r.uniform(-.2, .2)
        branches(r, (math.cos(a) * 0.6, math.sin(a) * 0.6, 6.6), (math.cos(a), math.sin(a), 0.75), 2.1, 0.36, 2, b, 0.75, 0.2, 2, 0.28, 7, tips, 0.04)
    for i, (p, d, l) in enumerate(tips):
        crown(p, (1.15, 1.1, 0.72), g, 570 + i, 14, 0.24)


def gr_gold():
    r = random.Random(45)
    m = paint("gld", (0.43, 0.41, 0.17), grad=((0.87, 0.74, 0.36), 1.0), mottle=0.1, ao=0.35)
    h = paint("gldh", (0.94, 0.82, 0.52), mottle=0.1, ao=0)
    tuft(r, (0, 0, 0), 90, 0.32, 1.2, 0.045, 0.6, m, (h, 0.07, 0.26, 0.28), up=0.6)
    tuft(r, (0.5, 0.1, 0), 45, 0.2, 0.95, 0.045, 0.7, m, (h, 0.06, 0.22, 0.2))


def gr_red():
    r = random.Random(46)
    m = paint("ogr", (0.42, 0.40, 0.19), grad=((0.76, 0.50, 0.28), 0.9), mottle=0.1, ao=0.35)
    h = paint("ogrh", (0.70, 0.36, 0.24), mottle=0.12, ao=0)
    tuft(r, (0, 0, 0), 80, 0.28, 1.0, 0.04, 0.7, m, (h, 0.09, 0.26, 0.4), up=0.6)


def gr_flowers():
    r = random.Random(47)
    m = paint("gfl", (0.34, 0.39, 0.17), grad=((0.61, 0.61, 0.30), 0.5), mottle=0.1, ao=0.35)
    tuft(r, (0, 0, 0), 70, 0.42, 0.52, 0.04, 0.6, m)
    cols = [paint("gf%d" % i, c, mottle=0, ao=0) for i, c in enumerate(((0.90, 0.45, 0.22), (0.95, 0.80, 0.30), (0.93, 0.90, 0.80)))]
    for i in range(20):
        a = r.uniform(0, TAU)
        q = 0.45 * math.sqrt(r.random())
        ball((math.cos(a) * q, math.sin(a) * q, r.uniform(0.34, 0.58)), (0.10, 0.10, 0.06), cols[i % 3 if i % 5 else 0], 1)


def gr_termite():
    m = paint("ter", (0.62, 0.42, 0.29), mottle=0.14, scale=2.4, ao=0.65, ao_m=0.5)
    r = random.Random(48)
    spire((0, 0, 0), 2.7, 0.75, 0.22, m, 3, rough=0.9, segs=16)
    for i in range(6):
        a = TAU * i / 6 + 0.3
        spire((math.cos(a) * 0.55, math.sin(a) * 0.5, 0), r.uniform(0.9, 1.9), 0.36, 0.1, m, 20 + i, rough=0.8, segs=12, rings=20)
    ball((0, 0, -0.1), (2.3, 2.0, 0.5), m, 3)


def gr_kopje():
    m = paint("kop", (0.66, 0.56, 0.47), mottle=0.14, scale=1.1, ao=0.65, ao_m=1.2, spots=((0.46, 0.42, 0.38), 1.0, 0.45), top=((0.76, 0.66, 0.54), 0.3))
    for i, (x, y, z, a, b, c) in enumerate(((0, 0.6, 0, 5.0, 3.8, 4.0), (-2.9, -0.2, 0, 3.0, 2.6, 2.4), (2.9, -0.1, 0, 3.4, 2.8, 2.7), (0.4, -1.7, 0, 2.6, 2.1, 1.7), (0.5, 0.5, 2.7, 2.9, 2.4, 2.0), (-2.0, -1.8, 0, 1.4, 1.2, 0.9), (2.7, -2.0, 0, 1.2, 1.0, 0.8))):
        rock((x, y, z), (a, b, c), m, 170 + i, cuts=3, rough=0.12, turn=i * 0.7)
    r = random.Random(3)
    g = paint("kopg", (0.44, 0.42, 0.18), grad=((0.84, 0.72, 0.36), 0.9), ao=0.3)
    for x, y in ((-1.2, -2.3), (1.7, -2.5), (-3.8, -1.5), (3.9, -1.4)):
        tuft(r, (x, y, 0), 26, 0.2, 0.8, 0.07, 0.7, g)


def gr_thorn():
    r = random.Random(49)
    b = paint("thb", (0.45, 0.37, 0.30))
    g = greens("th", (0.33, 0.37, 0.18), (0.45, 0.48, 0.24), (0.57, 0.58, 0.32), mottle=0.1, ao=0.4)
    tips = []
    for k in range(7):
        a = k * 0.9
        branches(r, (math.cos(a) * 0.1, math.sin(a) * 0.1, 0), (math.cos(a) * 0.9, math.sin(a) * 0.9, 1), 0.95, 0.055, 1, b, 0.75, 0.25, 3, 0.35, 5, tips, 0.018)
    for i, (p, d, l) in enumerate(tips):
        crown(p, (0.62, 0.6, 0.34), g, 590 + i, 12, 0.24)


def gr_aloe():
    r = random.Random(50)
    m = paint("alo", (0.38, 0.46, 0.33), mottle=0.12, ao=0.45, grad=((0.55, 0.60, 0.42), 1.0))
    st = paint("alos", (0.50, 0.36, 0.26))
    fl = paint("alof", (0.90, 0.40, 0.16), grad=((0.97, 0.66, 0.25), 1.9), mottle=0.06, ao=0.1)
    L = Leaves()
    for i in range(46):
        a = i * 2.4
        L.blade((math.cos(a) * 0.1, math.sin(a) * 0.1, 0.12), (math.cos(a), math.sin(a), 0), r.uniform(.6, .85), 0.15, -0.35, 0.25 + 0.95 * (i / 46), 5, fold=0.35, tip=0.7)
    L.done(m)
    for a, h in ((0.3, 1.75), (2.4, 1.5), (4.3, 1.35)):
        x, y = math.cos(a) * 0.22, math.sin(a) * 0.2
        tube([(0, 0, 0.3), (x * 0.8, y * 0.8, h * 0.6), (x, y, h)], [0.035, 0.03, 0.02], st, 5)
        spire((x, y, h - 0.45), 0.6, 0.09, 0.03, fl, 3, segs=8, rings=8)


# ================================================================== wetland
def moss_hang(r, pts, m, n=70, l=(0.7, 1.9)):
    L = Leaves()
    for i in range(n):
        p = V(r.choice(pts)) + V((r.uniform(-1.1, 1.1), r.uniform(-1.1, 1.1), r.uniform(-.4, .1)))
        k = r.uniform(*l)
        a = r.uniform(0, TAU)
        L.blade(p, (math.cos(a), math.sin(a), 0), k, 0.20, 0.0, -1.5, 5, tip=0.5, torn=0.4, rng=r)
    L.done(m)


def we_cypress():
    r = random.Random(61)
    b = paint("cyb", (0.46, 0.39, 0.34), mottle=0.2, stretch=(4, 4, 0.3), scale=1.6, ao=0.6, spots=((0.42, 0.47, 0.28), 1.4, 0.3))
    g = greens("cy", (0.22, 0.32, 0.20), (0.31, 0.42, 0.25), (0.42, 0.52, 0.31), mottle=0.12, ao=0.5, ao_m=0.9)
    hm = paint("cym", (0.55, 0.60, 0.48), mottle=0.14, ao=0.35)
    H = 17.0
    tube([(0, 0, -0.3), (0, 0, 1.2), (0.05, 0, 3.4), (0.1, 0, 9), (0.05, 0, H * 0.9)], [1.05, 0.72, 0.45, 0.32, 0.1], b, 20, 0.1, 5, (7, 0.95, 3.2))
    for i in range(9):
        a = r.uniform(0, TAU)
        q = r.uniform(1.7, 2.9)
        spire((math.cos(a) * q, math.sin(a) * q * 0.9, 0), r.uniform(0.35, 0.95), 0.17, 0.09, b, 30 + i, segs=8, rings=8)
    pads = []
    for i in range(10):
        t = i / 9
        a = i * 2.4
        R = 3.0 * (1 - t) ** 0.6 + 0.35
        z = H * (0.46 + 0.50 * t)
        c = V((math.cos(a) * R * 0.75, math.sin(a) * R * 0.75, z))
        pads.append(c)
        tube([(0.08, 0, z - 0.9), c], [0.13, 0.05], b, 6)
        s = 3.7 * (1 - t) ** 0.55 + 1.1
        crown(c, (s, s * 0.9, s * 0.40), g, 610 + i, 44, 0.13, low=-0.2, flat=0.55)
    moss_hang(r, pads[:7], hm, 90)


def we_willow():
    r = random.Random(63)
    b = paint("wib", (0.40, 0.34, 0.28), mottle=0.22, stretch=(4, 4, 0.4))
    m = paint("wil", (0.34, 0.42, 0.20), grad=((0.60, 0.64, 0.33), 8.5), mottle=0.12, ao=0.35)
    g = greens("wi", (0.27, 0.36, 0.17), (0.38, 0.46, 0.21), (0.51, 0.57, 0.28), mottle=0.1, ao=0.45, ao_m=0.8)
    tube([(0, 0, -0.1), (0.2, 0, 1.6), (0.1, 0, 3.3)], [0.55, 0.42, 0.34], b, 12, 0.2, 6, (5, 0.35, 1.0))
    L = Leaves()
    for i in range(9):
        a = TAU * i / 9 + r.uniform(-.2, .2)
        R = r.uniform(1.8, 2.9)
        e = V((math.cos(a) * R, math.sin(a) * R, 6.4 + r.uniform(-.5, .5)))
        tube([(0.1, 0, 3.0), (e.x * 0.45, e.y * 0.45, 5.4), e], [0.2, 0.13, 0.05], b, 6)
        crown(e, (2.6, 2.5, 1.7), g, 640 + i, 34, 0.15)
        for k in range(34):
            q = a + r.uniform(-0.75, 0.75)
            p = V((math.cos(q), math.sin(q), 0)) * (R + r.uniform(-0.6, 1.25))
            p.z = e.z + r.uniform(-.3, .5)
            L.blade(p, (math.cos(q), math.sin(q), 0), r.uniform(2.6, p.z - 0.7), 0.22, 1.0, r.uniform(-1.35, -0.7), 9, tip=0.35, torn=0.55, rng=r)
    crown((0, 0, 7.3), (3.6, 3.5, 2.0), g, 660, 50, 0.13)
    L.done(m)


def we_snag():
    r = random.Random(65)
    b = paint("sng", (0.62, 0.59, 0.54), mottle=0.22, stretch=(4, 4, 0.3), scale=1.8, ao=0.55, spots=((0.40, 0.44, 0.26), 1.3, 0.3))
    tube([(0, 0, -0.3), (0.1, 0, 2.0), (0.25, 0, 4.6), (0.2, 0, 6.6)], [0.50, 0.34, 0.26, 0.12], b, 12, 0.18, 3, (5, 0.4, 1.1))
    branches(r, (0.2, 0, 3.6), (0.9, -0.2, 0.55), 1.6, 0.14, 1, b, 0.7, 0.1, 2, 0.35, 7)
    branches(r, (0.2, 0, 4.7), (-0.9, 0.1, 0.6), 1.2, 0.11, 1, b, 0.7, 0.1, 2, 0.35, 7)
    f = paint("sngf", (0.80, 0.58, 0.34), mottle=0.1, ao=0.3)
    for z, a in ((1.4, -1.2), (1.9, -1.9), (2.5, -1.4)):
        ball((0.1 + math.cos(a) * 0.36, math.sin(a) * 0.36, z), (0.42, 0.34, 0.1), f, 2)


def we_sedge():
    r = random.Random(66)
    root = paint("sdr", (0.32, 0.25, 0.18), mottle=0.2)
    m = paint("sdg", (0.27, 0.36, 0.16), grad=((0.58, 0.61, 0.30), 0.9), mottle=0.1, ao=0.45)
    ball((0, 0, 0.1), (0.62, 0.58, 0.5), root, 3)
    tuft(r, (0, 0, 0.28), 130, 0.24, 0.85, 0.045, 1.3, m)


def we_cattail():
    r = random.Random(67)
    m = paint("cat", (0.28, 0.35, 0.16), grad=((0.60, 0.62, 0.31), 1.7), mottle=0.08, ao=0.4)
    st = paint("cats", (0.48, 0.48, 0.26))
    h = paint("cath", (0.38, 0.22, 0.12), mottle=0.08, ao=0.2)
    tuft(r, (0, 0, 0), 60, 0.48, 1.75, 0.06, 0.32, m, up=0.6)
    for i in range(13):
        a = r.uniform(0, TAU)
        q = 0.5 * math.sqrt(r.random())
        x, y, z = math.cos(a) * q, math.sin(a) * q, r.uniform(1.5, 2.1)
        e = V((x * 1.25, y * 1.25, z))
        tube([(x, y, 0), e], [0.018, 0.013], st, 5)
        spire((e.x, e.y, z - 0.35), 0.34, 0.052, 0.045, h, 2, segs=7, rings=6, rough=0.1)


def we_iris():
    r = random.Random(68)
    m = paint("iri", (0.27, 0.39, 0.22), grad=((0.48, 0.58, 0.32), 0.8), mottle=0.08, ao=0.4)
    f = paint("irf", (0.96, 0.82, 0.24), mottle=0.05, ao=0.05)
    f2 = paint("irp", (0.62, 0.50, 0.80), mottle=0.05, ao=0.05)
    tuft(r, (0, 0, 0), 38, 0.3, 0.9, 0.075, 0.35, m, up=0.6)
    for i in range(9):
        a = r.uniform(0, TAU)
        q = 0.32 * math.sqrt(r.random())
        p = V((math.cos(a) * q, math.sin(a) * q, r.uniform(0.7, 1.0)))
        for k in range(3):
            ball(p + V((math.cos(k * 2.1) * 0.05, math.sin(k * 2.1) * 0.05, 0)), (0.1, 0.1, 0.08), f if i % 3 else f2, 1)


def we_lily():
    r = random.Random(69)
    ms = [paint("ll%d" % i, c, mottle=0.1, scale=3, ao=0.35) for i, c in enumerate(((0.26, 0.42, 0.22), (0.35, 0.52, 0.26), (0.48, 0.54, 0.26)))]
    f = paint("llf", (0.95, 0.82, 0.86), mottle=0, ao=0)
    L = [Leaves() for _ in ms]
    spots = []
    for i in range(60):
        a = r.uniform(0, TAU)
        q = 1.6 * math.sqrt(r.random())
        s = r.uniform(0.17, 0.32)
        p = V((math.cos(a) * q, math.sin(a) * q * 0.85, 0.02))
        if any((p - o).length < (s + t) * 0.85 for o, t in spots):
            continue
        spots.append((p, s))
        bm = L[r.randrange(3)].bm
        cut = r.uniform(0, TAU)
        c = bm.verts.new(p + V((0, 0, 0.01)))
        ring = [bm.verts.new(p + V((math.cos(cut + 0.25 + (TAU - 0.5) * k / 12) * s, math.sin(cut + 0.25 + (TAU - 0.5) * k / 12) * s, 0.03))) for k in range(13)]
        for k in range(12):
            bm.faces.new((c, ring[k], ring[k + 1]))
        if i % 6 == 0:
            fl = Leaves()
            for k in range(9):
                fl.blade(p + V((0, 0, 0.05)), (math.cos(k * 0.7), math.sin(k * 0.7), 0), 0.15, 0.08, -0.3, 0.7, 3)
            fl.done(f)
    for l, m in zip(L, ms):
        l.done(m)


# ================================================================== coast
def co_palm(seed=71, H=9.5, lean=0.30, tag="cp"):
    r = random.Random(seed)
    b = paint(tag + "b", (0.58, 0.49, 0.39), mottle=0.14, ao=0.45, beds=(0.42, [(0.52, 0.43, 0.34), (0.42, 0.34, 0.27)], 0.05))
    m = paint(tag + "l", (0.30, 0.42, 0.17), mottle=0.12, ao=0.4, ao_m=0.9)
    m2 = paint(tag + "l2", (0.43, 0.55, 0.23), mottle=0.12, ao=0.35, ao_m=0.9)
    dead = paint(tag + "d", (0.62, 0.48, 0.29), mottle=0.12, ao=0.35)
    nut = paint(tag + "n", (0.42, 0.33, 0.18), mottle=0.1)
    pts = [(lean * H * (k / 9) ** 1.6 * 0.9, 0.05 * k, H * (k / 9) - 0.2) for k in range(10)]
    tube(pts, [0.30] + [0.20 - 0.007 * k for k in range(1, 10)], b, 9, 0.05, 1)
    top = V(pts[-1])
    La, Lb, Ld = Leaves(), Leaves(), Leaves()
    for i in range(20):
        a = i * 2.4
        rise = 1.15 - 1.3 * (i / 20)
        (La if i % 2 else Lb).frond(top + V((0, 0, 0.1)), (math.cos(a), math.sin(a), 0), r.uniform(2.9, 3.6), 1.15, 0.95, rise, 26, hang=0.55)
    for i in range(5):
        a = i * 1.3 + 0.5
        Ld.frond(top, (math.cos(a), math.sin(a), 0), 2.2, 0.8, 0.5, -0.75, 18, hang=0.4)
    La.done(m)
    Lb.done(m2)
    Ld.done(dead)
    for i in range(6):
        ball(top + V((math.cos(i) * 0.28, math.sin(i) * 0.28, -0.22)), (0.3, 0.3, 0.34), nut, 2)


def co_palm_short():
    co_palm(75, 5.4, 0.42, "cq")


def co_seagrape():
    r = random.Random(72)
    b = paint("sgb", (0.52, 0.42, 0.34))
    ms = [paint("sg%d" % i, c, mottle=0.08, ao=0.45) for i, c in enumerate(((0.22, 0.36, 0.20), (0.31, 0.47, 0.25), (0.45, 0.58, 0.32), (0.72, 0.38, 0.22)))]
    for i, (x, y, z, s) in enumerate(((0, 0, 0.95, 1.5), (1.0, -0.1, 0.72, 1.2), (-1.0, 0, 0.7, 1.2), (0.3, -0.7, 0.55, 1.1), (-0.5, -0.6, 0.5, 0.9))):
        lump((x, y, z), (s * 0.9, s * 0.85, s * 0.8), ms[0], 90 + i)
        for j in range(60):
            q = r.uniform(-0.35, 1.0)
            a = r.uniform(0, TAU)
            d = V((math.cos(a) * math.sqrt(1 - q * q), math.sin(a) * math.sqrt(1 - q * q), q))
            p = V((x, y, z)) + V((d.x * s, d.y * s * 0.95, d.z * s * 0.88)) * 0.5
            ball(p, (0.24, 0.24, 0.05), ms[3 if r.random() < 0.05 else min(2, int((q + 0.6) * 1.6 + r.random()))], 1, d.to_track_quat("Z", "Y") @ Euler((r.uniform(-.5, .5), r.uniform(-.5, .5), 0)).to_quaternion())
    for k in range(5):
        a = k * 1.3
        tube([(0, 0, 0), (math.cos(a) * 0.7, math.sin(a) * 0.6, 0.6)], [0.07, 0.04], b, 5)


def co_beachgrass():
    r = random.Random(73)
    m = paint("bgr", (0.40, 0.46, 0.25), grad=((0.74, 0.73, 0.44), 0.7), mottle=0.1, ao=0.35)
    h = paint("bgh", (0.86, 0.76, 0.52), mottle=0.08, ao=0)
    tuft(r, (0, 0, 0), 60, 0.26, 0.8, 0.045, 0.8, m, (h, 0.06, 0.2, 0.2))
    tuft(r, (0.5, 0.15, 0), 35, 0.16, 0.6, 0.04, 0.9, m)
    tuft(r, (-0.45, -0.1, 0), 30, 0.15, 0.55, 0.04, 0.9, m)


def co_drift():
    r = random.Random(74)
    m = paint("drf", (0.74, 0.69, 0.61), mottle=0.18, stretch=(0.4, 3, 3), scale=2.4, ao=0.55)
    log((-2.2, 0.1, 0.24), (2.5, 0.2, 0.18), 0.32, 0.09, m, 5, 0.16, 11, 5)
    tube([(0.2, 0, 0.35), (0.9, -0.4, 0.75), (1.2, -0.5, 1.15)], [0.12, 0.08, 0.03], m, 6)
    for i in range(7):
        a = i * 0.9
        tube([(-2.2, 0.1, 0.28), (-2.6, 0.1 + math.cos(a) * 0.35, 0.3 + math.sin(a) * 0.32), (-2.9, 0.1 + math.cos(a) * 0.62, 0.34 + math.sin(a) * 0.55)], [0.11, 0.07, 0.02], m, 5)
    log((-0.6, -0.8, 0.07), (1.1, -1.05, 0.06), 0.08, 0.04, m, 8, 0.08, 7, 0)
    lie(0.28)


def co_tiderock():
    r = random.Random(76)
    m = paint("tid", (0.30, 0.31, 0.34), mottle=0.16, scale=1.8, ao=0.6, spots=((0.70, 0.69, 0.64), 5.0, 0.2), top=((0.27, 0.38, 0.17), 0.65))
    rock((0, 0, 0), (2.5, 1.9, 1.5), m, 201, rough=0.25)
    rock((1.7, -0.5, 0), (1.5, 1.2, 0.9), m, 202, rough=0.25)
    rock((-1.6, -0.5, 0), (1.2, 1.0, 0.6), m, 203)
    rock((0.5, -1.4, 0), (0.7, 0.6, 0.4), m, 204)
    o = paint("tids", (0.92, 0.50, 0.24), mottle=0.05, ao=0.2)
    L = Leaves()
    for k in range(5):
        L.blade((0.55, -1.0, 0.42), (math.cos(k * 1.256), math.sin(k * 1.256), 0), 0.17, 0.09, 0.3, 0.1, 3, tip=0.5)
    L.done(o)


def co_stack():
    m = paint("sst", (0.50, 0.46, 0.43), beds=(3.0, [(0.52, 0.48, 0.44), (0.43, 0.39, 0.38), (0.60, 0.55, 0.49), (0.47, 0.43, 0.41)], 0.4), mottle=0.14, ao=0.6, ao_m=1.2, top=((0.40, 0.47, 0.24), 0.75))
    spire((0, 0, 0), 10.5, 2.6, 2.0, m, 14, beds=0.10, rough=0.6, segs=24, rings=56, waist=(0.10, 0.22))
    spire((3.4, -0.6, 0), 5.0, 1.5, 0.9, m, 18, beds=0.12, rough=0.6, segs=18, rings=30, waist=(0.12, 0.2))
    rock((-2.8, -1.2, 0), (1.8, 1.4, 1.1), m, 211)
    rock((1.4, -2.5, 0), (1.4, 1.1, 0.8), m, 212)
    g = paint("sstg", (0.36, 0.44, 0.20), grad=((0.60, 0.64, 0.32), 11.2), ao=0.3)
    r = random.Random(3)
    for i in range(16):
        a = r.uniform(0, TAU)
        q = 1.5 * math.sqrt(r.random())
        tuft(r, (math.cos(a) * q, math.sin(a) * q, 10.1), 10, 0.2, 0.6, 0.1, 1.0, g)


def co_shells():
    r = random.Random(77)
    cs = [paint("sh%d" % i, c, mottle=0.08, scale=8, ao=0.35) for i, c in enumerate(((0.95, 0.90, 0.82), (0.90, 0.68, 0.58), (0.62, 0.50, 0.46), (0.80, 0.77, 0.74)))]
    w = paint("shw", (0.30, 0.27, 0.14), mottle=0.15, ao=0.4)
    for i in range(22):
        a = r.uniform(0, TAU)
        q = 0.75 * math.sqrt(r.random())
        s = r.uniform(0.07, 0.15)
        ball((math.cos(a) * q, math.sin(a) * q * 0.7, s * 0.25), (s, s * 0.85, s * 0.55), cs[r.randrange(4)], 1, Euler((r.uniform(-.4, .4), r.uniform(-.4, .4), r.uniform(0, 3))).to_quaternion())
    L = Leaves()
    for i in range(16):
        a = r.uniform(-0.6, 0.6) + (0 if i % 2 else math.pi)
        L.blade((r.uniform(-.3, .3), r.uniform(-.2, .2), 0.03), (math.cos(a), math.sin(a), 0), r.uniform(.3, .6), 0.08, 0.05, 0.05, 6, torn=0.6, rng=r)
    L.done(w)


# ================================================================== jungle
def ju_kapok():
    """the giant over the canopy: buttress roots, a bare pale trunk, spreading storeys of leaves"""
    r = random.Random(81)
    b = paint("kab", (0.55, 0.51, 0.44), mottle=0.16, stretch=(3, 3, 0.3), scale=1.2, ao=0.55, ao_m=1.4, spots=((0.40, 0.47, 0.27), 0.9, 0.35))
    g = greens("ka", (0.13, 0.25, 0.11), (0.20, 0.35, 0.14), (0.31, 0.46, 0.18), (0.42, 0.55, 0.24), mottle=0.12, scale=1.2, ao=0.55, ao_m=1.3)
    v = paint("kav", (0.24, 0.35, 0.15), mottle=0.14, ao=0.3)
    H = 27.0
    tube([(0, 0, -0.3), (0, 0, 2), (0, 0, 5), (0.1, 0, 13), (0.1, 0, H * 0.78)], [1.0, 0.95, 0.82, 0.68, 0.35], b, 24, 0.08, 4, (6, 2.3, 5.2))
    pads = [((0, 0, H * 0.93), 8.2)]
    for i in range(7):
        a = TAU * i / 7 + r.uniform(-.2, .2)
        R = r.uniform(4.2, 5.4)
        pads.append(((math.cos(a) * R, math.sin(a) * R, H * r.uniform(0.76, 0.86)), r.uniform(5.8, 7.0)))
    for i in range(4):
        a = TAU * i / 4 + 0.5
        pads.append(((math.cos(a) * 3.4, math.sin(a) * 3.4, H * 0.64), 4.4))
    for i, (c, s) in enumerate(pads):
        z0 = c[2] - 3.2
        tube([(0.1, 0, z0), (c[0] * 0.5, c[1] * 0.5, c[2] - 1.3), c], [0.34, 0.24, 0.1], b, 7)
        crown(c, (s, s * 0.95, s * 0.36), g, 700 + i, 62, 0.12, low=-0.22, flat=0.55)
    L = Leaves()
    for i in range(46):
        c, s = pads[r.randrange(1, len(pads))]
        a = r.uniform(0, TAU)
        p = V(c) + V((math.cos(a) * s * 0.4, math.sin(a) * s * 0.4, -0.7))
        L.blade(p, (1, 0, 0), r.uniform(2.5, 8.5), 0.16, 0.0, -1.55, 8, tip=0.3, torn=0.5, rng=r)
    L.done(v)


def ju_broad():
    broad("jbr", 15.5, ((0.12, 0.24, 0.11), (0.18, 0.33, 0.13), (0.28, 0.45, 0.17), (0.40, 0.54, 0.22)), 9, 11.0, 10, 0.44, (0.42, 0.37, 0.31), 54, 0.16)
    r = random.Random(4)
    v = paint("jbv", (0.22, 0.34, 0.14), ao=0.3)
    L = Leaves()
    for i in range(30):
        a = r.uniform(0, TAU)
        q = r.uniform(2.5, 5)
        L.blade((math.cos(a) * q, math.sin(a) * q, r.uniform(7, 10)), (1, 0, 0), r.uniform(1.5, 5), 0.14, 0, -1.55, 7, tip=0.3, torn=0.5, rng=r)
    L.done(v)
    f = paint("jbf", (0.90, 0.38, 0.32), mottle=0.1, ao=0.1)
    for i in range(26):
        a = r.uniform(0, TAU)
        q = r.uniform(2.0, 5.2)
        ball((math.cos(a) * q, math.sin(a) * q, 8.5 + 4.8 * (1 - q / 5.6) + r.uniform(0.5, 1.6)), (0.42, 0.42, 0.3), f, 1)


def ju_treefern():
    r = random.Random(83)
    b = paint("tfb", (0.30, 0.22, 0.17), mottle=0.24, scale=4)
    m = paint("tfl", (0.24, 0.41, 0.16), mottle=0.1, ao=0.4)
    m2 = paint("tfl2", (0.38, 0.54, 0.22), mottle=0.1, ao=0.35)
    d = paint("tfd", (0.45, 0.33, 0.19), ao=0.3)
    tube([(0, 0, -0.1), (0.1, 0, 1.8), (0.25, 0, 3.7)], [0.24, 0.17, 0.17], b, 9, 0.2, 3)
    t = V((0.25, 0, 3.75))
    A, B, D = Leaves(), Leaves(), Leaves()
    for i in range(20):
        a = i * 2.4
        (A if i % 2 else B).frond(t, (math.cos(a), math.sin(a), 0), r.uniform(2.1, 2.7), 0.85, 1.0, 1.05 - 0.75 * i / 20, 26, hang=0.2)
    for i in range(6):
        D.frond(t, (math.cos(i * 1.1), math.sin(i * 1.1), 0), 1.6, 0.4, 0.3, -1.1, 14)
    A.done(m)
    B.done(m2)
    D.done(d)


def ju_banana():
    r = random.Random(84)
    st = paint("bas", (0.47, 0.50, 0.27), mottle=0.18, stretch=(3, 3, 0.4))
    m = paint("bal", (0.28, 0.46, 0.17), mottle=0.12, stretch=(1, 1, 1), ao=0.4)
    m2 = paint("bal2", (0.44, 0.60, 0.24), mottle=0.12, ao=0.35)
    A, B = Leaves(), Leaves()
    for x, y, h, n in ((0, 0, 2.5, 10), (0.9, -0.3, 1.7, 8), (-0.8, -0.1, 1.9, 8)):
        tube([(x, y, -0.1), (x * 1.05, y, h * 0.6), (x * 1.1, y, h)], [0.17, 0.13, 0.08], st, 8)
        for i in range(n):
            a = i * 2.4 + x
            (A if i % 2 else B).blade((x * 1.1, y, h - 0.1), (math.cos(a), math.sin(a), 0), r.uniform(1.6, 2.2), 0.56, 0.85, 1.25 - 0.85 * i / n, 10, fold=0.22, tip=0.45, torn=0.28, rng=r)
    A.done(m)
    B.done(m2)
    f = paint("baf", (0.72, 0.22, 0.24), ao=0.2)
    tube([(0.1, 0, 2.4), (0.5, -0.4, 2.3), (0.62, -0.55, 1.75)], [0.05, 0.045, 0.04], st, 6)
    ball((0.62, -0.55, 1.6), (0.2, 0.2, 0.36), f, 2)


def ju_taro():
    r = random.Random(85)
    m = paint("tar", (0.20, 0.38, 0.16), mottle=0.1, ao=0.45)
    m2 = paint("tar2", (0.35, 0.53, 0.22), mottle=0.1, ao=0.35)
    st = paint("tars", (0.37, 0.45, 0.25))
    A, B = Leaves(), Leaves()
    for i in range(17):
        a = i * 2.4
        q = 0.25 + 0.75 * (i / 17)
        h = 1.55 - 0.95 * (i / 17) + r.uniform(-.1, .1)
        e = V((math.cos(a) * q, math.sin(a) * q, h))
        tube([(0, 0, 0), (e.x * 0.45, e.y * 0.45, h * 0.7), e], [0.04, 0.03, 0.02], st, 5)
        (A if i % 2 else B).blade(e - V((math.cos(a), math.sin(a), 0)) * 0.22, (math.cos(a), math.sin(a), 0), r.uniform(0.8, 1.05), 0.68, 0.45, -0.25, 8, fold=0.16, tip=0.6, belly=0.8)
    A.done(m)
    B.done(m2)


def ju_heliconia():
    r = random.Random(86)
    m = paint("hel", (0.23, 0.42, 0.17), mottle=0.1, ao=0.45)
    m2 = paint("hel2", (0.36, 0.55, 0.23), mottle=0.1, ao=0.35)
    red_ = paint("helr", (0.85, 0.20, 0.13), mottle=0.06, ao=0.1)
    ye = paint("hely", (0.97, 0.74, 0.22), mottle=0, ao=0)
    A, B, R, Y = Leaves(), Leaves(), Leaves(), Leaves()
    for i in range(26):
        a = i * 2.4
        q = 0.4 * math.sqrt(i / 26)
        (A if i % 2 else B).blade((math.cos(a) * q, math.sin(a) * q, 0.05), (math.cos(a), math.sin(a), 0), r.uniform(0.9, 1.45), 0.24, 0.6, 1.4 - 0.5 * i / 26, 7, fold=0.2, tip=0.7)
    for k in range(5):
        a = k * 1.3 + 0.4
        x, y, h = math.cos(a) * 0.3, math.sin(a) * 0.28, r.uniform(1.0, 1.4)
        tube([(x * 0.4, y * 0.4, 0), (x, y, h)], [0.02, 0.018], m, 5)
        for j in range(5):
            s = 1 if j % 2 else -1
            R.blade((x, y, h - 0.32 + j * 0.09), (s, -0.25, 0), 0.24, 0.10, -0.4, 0.45, 4, tip=0.6)
            Y.blade((x, y - 0.03, h - 0.30 + j * 0.09), (s, -0.25, 0), 0.10, 0.05, -0.4, 0.5, 3)
    for l, mm in ((A, m), (B, m2), (R, red_), (Y, ye)):
        l.done(mm)


def ju_ferns():
    r = random.Random(87)
    m = paint("jfe", (0.18, 0.35, 0.14), grad=((0.38, 0.56, 0.23), 0.8), mottle=0.1, ao=0.45)
    L = Leaves()
    for c, n, l in (((0, 0, 0), 13, 1.05), ((0.65, -0.25, 0), 9, 0.75), ((-0.6, -0.2, 0), 9, 0.75)):
        fern(L, r, c, n, l, 0.30, (0.5, 1.2), 18)
    L.done(m)


def ju_log():
    r = random.Random(88)
    b = paint("jlb", (0.33, 0.27, 0.20), mottle=0.24, stretch=(0.5, 3, 3), scale=2.2, ao=0.6, top=((0.27, 0.42, 0.16), 1.0))
    m = paint("jll", (0.26, 0.44, 0.17), ao=0.35)
    o = paint("jlf", (0.93, 0.60, 0.24), mottle=0.08, ao=0.2)
    p = paint("jlp", (0.86, 0.45, 0.66), mottle=0.05, ao=0.05)
    log((-3.0, 0.1, 0.42), (3.1, 0, 0.32), 0.50, 0.28, b, 9, 0.12, 11, 5)
    for i in range(12):
        ball((r.uniform(-2.6, 2.6), -0.38 + r.uniform(-.05, .05), r.uniform(0.35, 0.7)), (0.26, 0.2, 0.06), o, 2)
    L = Leaves()
    for x in (-2.2, -0.6, 1.1, 2.4):
        fern(L, r, (x, -0.1, 0.72), 8, 0.6, 0.2, (0.3, 1.0), 9)
    L.done(m)
    for x in (-1.4, 0.3, 1.8):
        for k in range(4):
            ball((x + k * 0.08, -0.35, 0.78 + 0.05 * (k % 2)), (0.1, 0.1, 0.08), p, 1)
    lie(-0.34)


def ju_bamboo():
    r = random.Random(89)
    st = paint("bms", (0.50, 0.56, 0.24), mottle=0.12, ao=0.4, beds=(0.9, [(0.53, 0.59, 0.26), (0.50, 0.56, 0.24), (0.66, 0.68, 0.38)], 0.05))
    m = paint("bml", (0.27, 0.40, 0.15), mottle=0.1, ao=0.35)
    m2 = paint("bml2", (0.44, 0.56, 0.22), mottle=0.1, ao=0.3)
    A, B = Leaves(), Leaves()
    for i in range(20):
        a = r.uniform(0, TAU)
        q = 0.85 * math.sqrt(r.random())
        h = r.uniform(6.5, 10.0)
        o = V((math.cos(a), math.sin(a), 0))
        pts = [o * (q + 1.9 * (k / 6) ** 2.4 * (0.35 + q)) + V((0, 0, h * k / 6 * (1 - 0.05 * k / 6))) for k in range(7)]
        tube(pts, [0.075 - 0.009 * k for k in range(7)], st, 6)
        for j in range(26):
            u = r.uniform(0.32, 1.0) ** 0.8
            k = min(5, int(u * 6))
            p = pts[k].lerp(pts[k + 1], u * 6 - k)
            d = r.uniform(0, TAU)
            (A if j % 2 else B).blade(p, (math.cos(d), math.sin(d), 0), r.uniform(0.6, 1.1), 0.17, 1.1, r.uniform(-0.1, 0.7), 4, tip=0.6)
    A.done(m)
    B.done(m2)


# ================================================================== lava
def la_columns():
    r = random.Random(91)
    ms = [paint("lc%d" % i, c, mottle=0.14, scale=1.6, ao=0.7, ao_m=0.8, top=((0.46, 0.43, 0.43), 0.45)) for i, c in enumerate(((0.27, 0.25, 0.28), (0.33, 0.30, 0.32), (0.23, 0.21, 0.24)))]
    s = 0.46
    for j in range(-3, 5):
        for i in range(-5, 6):
            x = (i + (j % 2) * 0.5) * s * 1.78
            y = j * s * 1.54
            q = math.hypot(x * 0.55, y * 0.9 - 0.4)
            h = 5.2 - q * 1.9 + r.uniform(-.5, .5) + (0.9 if j > 1 else 0)
            if h < 0.35 or r.random() < 0.05:
                continue
            column((x, y), s * 1.0, h, ms[r.randrange(3)], r.randrange(9999), (0.03, 0.02))
    for i in range(6):
        cube((r.uniform(-3.5, 3.5), r.uniform(-3.2, -2.4), 0.25), (0.75, 0.6, 0.55), ms[i % 3], (r.uniform(-.5, .5), r.uniform(-.5, .5), r.uniform(0, 3)))


def la_spire():
    m = paint("lsp", (0.25, 0.22, 0.24), mottle=0.2, scale=1.6, ao=0.7, ao_m=0.8, spots=((0.46, 0.25, 0.19), 1.0, 0.4))
    r = random.Random(92)
    for x, y, h, q, s, l in ((0, 0, 7.4, 1.15, 3, 0.03), (1.4, -0.3, 4.6, 0.8, 7, 0.10), (-1.3, 0.1, 5.2, 0.85, 9, -0.07), (0.5, -1.3, 2.4, 0.6, 12, 0.02), (-2.3, -0.7, 2.3, 0.6, 15, -0.12)):
        spire((x, y, 0), h, q, 0.12, m, s, rough=1.3, segs=14, lean=(l, 0))
    for i in range(5):
        rock((r.uniform(-3, 3), r.uniform(-2.3, -1.6), 0), (r.uniform(.6, 1.2), r.uniform(.5, .9), r.uniform(.4, .8)), m, 220 + i, rough=0.3, sub=3)


def la_ropes():
    """ropy lava, wrinkled as it cooled, one crack still warm"""
    m = paint("lro", (0.23, 0.21, 0.24), mottle=0.14, scale=1.2, ao=0.95, ao_m=0.55, top=((0.40, 0.38, 0.42), 0.30))
    import bmesh as _b
    bm = _b.new()
    n = 90
    g = [[None] * n for _ in range(n)]
    off = V((4, 7, 1))
    for j in range(n):
        for i in range(n):
            x = (i / (n - 1) - 0.5) * 5.2
            y = (j / (n - 1) - 0.5) * 4.2
            q = math.hypot(x / 2.6, y / 2.1) + 0.25 * noise.noise(V((x * 0.8, y * 0.8, 3)))
            h = 0.62 * max(0.0, 1 - q ** 3) ** 0.6 if q < 1 else -0.2
            bend = y + 0.24 * x * x + 0.5 * noise.noise(V((x, y, 0)) * 0.7 + off)
            h += (abs(math.sin(bend * 4.6)) ** 0.7 - 0.5) * 0.42 * max(0, 1 - q) ** 0.5
            if abs(noise.noise(V((x * 0.75, y * 0.75, 21)))) < 0.035 and q < 0.8:
                h -= 0.22
            g[j][i] = bm.verts.new((x, y, h - 0.05))
    for j in range(n - 1):
        for i in range(n - 1):
            bm.faces.new((g[j][i], g[j][i + 1], g[j + 1][i + 1], g[j + 1][i]))
    link("ropes", bm, m)


def la_scoria():
    r = random.Random(94)
    ms = [paint("ls%d" % i, c, mottle=0.24, scale=4, ao=0.7, ao_m=0.4) for i, c in enumerate(((0.28, 0.22, 0.23), (0.46, 0.25, 0.20), (0.21, 0.19, 0.22)))]
    for i, (x, y, s) in enumerate(((0, 0, 1.9), (1.5, -0.3, 1.3), (-1.4, -0.2, 1.2), (0.6, -1.2, 0.9), (-0.7, -1.3, 0.7), (2.4, -1.0, 0.6), (-2.2, -1.0, 0.5))):
        rock((x, y, 0), (s * 1.2, s, s * 0.95), ms[i % 3], 230 + i, cuts=5, rough=0.42, freq=2.0, fine=0.10)


def la_silversword():
    r = random.Random(95)
    m = paint("siv", (0.58, 0.64, 0.60), grad=((0.84, 0.88, 0.82), 0.6), mottle=0.08, ao=0.5)
    st = paint("sis", (0.50, 0.42, 0.36))
    f = paint("sif", (0.62, 0.28, 0.40), grad=((0.86, 0.60, 0.55), 1.7), mottle=0.1, ao=0.2)
    L = Leaves()
    for i in range(110):
        a = i * 2.4
        t = i / 110
        L.blade((math.cos(a) * 0.05, math.sin(a) * 0.05, 0.12 + 0.1 * t), (math.cos(a), math.sin(a), 0), 0.52, 0.06, -0.25, 0.08 + 1.35 * t, 4, tip=0.6)
    L.done(m)
    tube([(0, 0, 0.2), (0.02, 0, 1.6)], [0.06, 0.03], st, 6)
    for i in range(40):
        a = i * 2.4
        t = i / 40
        q = 0.2 * (1 - t) + 0.05
        ball((math.cos(a) * q, math.sin(a) * q, 0.65 + 1.0 * t), (0.12, 0.12, 0.10), f, 1)


def la_charred():
    r = random.Random(96)
    b = paint("lch", (0.17, 0.15, 0.17), mottle=0.3, stretch=(4, 4, 0.4), scale=2.2, ao=0.5, spots=((0.45, 0.42, 0.42), 1.8, 0.35))
    tube([(0, 0, -0.2), (0.1, 0, 1.7), (0.0, 0, 3.8), (0.15, 0, 5.2)], [0.34, 0.25, 0.17, 0.05], b, 10, 0.25, 5, (4, 0.25, 0.7))
    branches(r, (0.05, 0, 2.3), (0.8, -0.2, 0.8), 1.4, 0.11, 1, b, 0.7, 0.2, 2, 0.35, 6)
    branches(r, (0.03, 0, 3.1), (-0.8, 0.1, 0.8), 1.2, 0.09, 1, b, 0.7, 0.2, 2, 0.35, 6)
    branches(r, (0.05, 0, 3.8), (0.5, 0.4, 1.0), 0.9, 0.07, 1, b, 0.7, 0.2, 2, 0.3, 6)


def la_vent():
    """a small spatter cone, its lip yellow with sulphur, dull red inside"""
    m = paint("lve", (0.27, 0.23, 0.25), mottle=0.2, scale=2.4, ao=0.6, ao_m=0.5, spots=((0.50, 0.27, 0.20), 1.6, 0.4))
    y = paint("lvy", (0.86, 0.75, 0.29), mottle=0.18, scale=4, ao=0.35)
    h = paint("lvh", (0.70, 0.22, 0.10), mottle=0.3, ao=0.3)
    import bmesh as _b
    for lo, hi, mm, k in ((0.0, 0.86, m, 0.0), (0.80, 1.12, y, 0.03)):
        bm = _b.new()
        prev = None
        for a_ in range(15):
            t = lo + (hi - lo) * a_ / 14
            R = (2.0 - 1.35 * t ** 0.65 if t < 1 else 0.65 - (t - 1) * 1.6) + k
            z = 1.65 * t ** 1.25 if t < 1 else 1.65 - (t - 1) * 2.2
            row = []
            for i in range(26):
                a = TAU * i / 26
                q = R * (1 + 0.30 * noise.noise(V((math.cos(a) * 1.8, math.sin(a) * 1.8, z * 1.2))))
                row.append(bm.verts.new((math.cos(a) * q, math.sin(a) * q, z - 0.15 + 0.12 * noise.noise(V((math.cos(a) * 3, math.sin(a) * 3, 5))))))
            if prev:
                for i in range(26):
                    bm.faces.new((prev[i], prev[(i + 1) % 26], row[(i + 1) % 26], row[i]))
            prev = row
        link("cone", bm, mm)
    ball((0, 0, 0.95), (1.0, 1.0, 0.7), h, 3)
    for i in range(5):
        rock((math.cos(i * 1.4) * 2.1, -abs(math.sin(i * 1.4)) * 1.7 - 0.2, 0), (0.6, 0.5, 0.4), m, 240 + i, sub=3, rough=0.3)


def la_fireweed():
    r = random.Random(97)
    m = paint("lfw", (0.32, 0.36, 0.22), grad=((0.50, 0.52, 0.32), 0.8), ao=0.35)
    f = [paint("lff%d" % i, c, mottle=0.08, ao=0.08) for i, c in enumerate(((0.72, 0.28, 0.52), (0.86, 0.46, 0.66)))]
    L = Leaves()
    for i in range(15):
        a = r.uniform(0, TAU)
        q = 0.42 * math.sqrt(r.random())
        x, y, h = math.cos(a) * q, math.sin(a) * q, r.uniform(0.75, 1.25)
        tube([(x, y, 0), (x * 1.1, y * 1.1, h)], [0.014, 0.01], m, 4)
        for j in range(9):
            d = j * 2.4
            L.blade((x, y, h * (0.1 + 0.5 * j / 9)), (math.cos(d), math.sin(d), 0), 0.2, 0.05, 0.5, 0.6, 3)
        for j in range(8):
            t = j / 8
            ball((x * 1.1 + r.uniform(-.05, .05) * (1 - t), y * 1.1, h * (0.62 + 0.42 * t)), (0.10 * (1.15 - t), 0.10 * (1.15 - t), 0.08), f[r.randrange(2)], 1)
    L.done(m)


# id: land, dot (m), kind, sway, body [class, radius m or share, cover m] or None, footprint radius (m), true shadow, what for
T, S = 0.08, 0.05
PIECES = {
    "de_ironwood": ("desert", 0.07, "tree", 0.14, ["trunk", -0.35, 2.0], 0.5, 1), "de_stack": ("desert", T, "rock", 0, ["rock", 0.8, 3.5], 2.6, 1),
    "de_creosote": ("desert", S, "plant", 0.7, ["brush", 0, 0], 0.5, 0),
    "dn_marram": ("dunes", S, "plant", 0.95, ["brush", 0, 0], 0.3, 0), "dn_ring": ("dunes", S, "plant", 0.6, ["brush", 0, 0], 0.0, 0),
    "dn_tamarisk": ("dunes", 0.06, "plant", 0.4, ["brush", 0, 0], 1.2, 1), "dn_saxaul": ("dunes", 0.07, "tree", 0.12, ["trunk", -0.4, 1.5], 0.6, 1),
    "dn_ventifact": ("dunes", 0.06, "rock", 0, ["rock", 0.7, 1.2], 1.3, 1), "dn_ribs": ("dunes", 0.06, "prop", 0, ["rock", 0.6, 1.6], 1.8, 1),
    "sl_crystals": ("salt", S, "rock", 0, ["rock", 0.7, 0.7], 0.8, 1), "sl_tower": ("salt", 0.07, "rock", 0, ["rock", 0.75, 3.0], 1.6, 1),
    "sl_samphire": ("salt", S, "plant", 0.15, ["brush", 0, 0], 0.0, 0), "sl_plates": ("salt", 0.06, "rock", 0, None, 0.6, 1),
    "sl_deadtree": ("salt", 0.07, "tree", 0.04, ["trunk", -0.3, 1.5], 0.4, 1),
    "cn_pinnacle": ("canyon", 0.09, "rock", 0, ["rock", 0.85, 6.0], 3.4, 1), "cn_boulders": ("canyon", 0.07, "rock", 0, ["rock", 0.75, 1.8], 1.7, 1),
    "cn_ledge": ("canyon", 0.07, "rock", 0, ["rock", 0.75, 2.2], 2.2, 1), "cn_juniper": ("canyon", 0.07, "tree", 0.12, ["trunk", -0.45, 2.0], 0.7, 1),
    "cn_redbrush": ("canyon", S, "plant", 0.7, ["brush", 0, 0], 0.4, 0), "cn_sotol": ("canyon", S, "plant", 0.45, ["cactus", -0.4, 0], 0.4, 0),
    "hi_tor": ("high", 0.07, "rock", 0, ["rock", 0.8, 3.5], 2.2, 1), "hi_lichen": ("high", 0.06, "rock", 0, ["rock", 0.75, 1.3], 1.2, 1),
    "hi_rowan": ("high", 0.07, "tree", 0.2, ["trunk", -0.3, 2.0], 0.5, 1), "hi_heather": ("high", S, "plant", 0.45, ["brush", 0, 0], 0.5, 0),
    "hi_tussock": ("high", S, "plant", 0.95, ["brush", 0, 0], 0.0, 0), "hi_gorse": ("high", 0.06, "plant", 0.4, ["brush", 0, 0], 0.9, 0),
    "fo_oak": ("forest", T, "tree", 0.12, ["trunk", -0.7, 3.0], 0.9, 1), "fo_rust": ("forest", T, "tree", 0.14, ["trunk", -0.45, 3.0], 0.7, 1),
    "fo_fir": ("forest", T, "tree", 0.10, ["trunk", -0.5, 3.0], 0.8, 1), "fo_sapling": ("forest", 0.06, "tree", 0.35, ["brush", 0, 0], 0.3, 1),
    "fo_hazel": ("forest", 0.06, "plant", 0.45, ["brush", 0, 0], 1.0, 1), "fo_windfall": ("forest", 0.06, "prop", 0, ["rock", 0.4, 1.0], 1.2, 1),
    "fo_bracken": ("forest", S, "plant", 0.8, ["brush", 0, 0], 0.4, 0), "fo_mossrock": ("forest", 0.06, "rock", 0, ["rock", 0.75, 1.7], 1.4, 1),
    "gr_umbrella": ("grass", T, "tree", 0.12, ["trunk", -0.5, 3.0], 0.8, 1), "gr_baobab": ("grass", T, "tree", 0.05, ["trunk", -1.7, 4.0], 1.8, 1),
    "gr_gold": ("grass", S, "plant", 1.0, ["brush", 0, 0], 0.0, 0), "gr_red": ("grass", S, "plant", 1.0, ["brush", 0, 0], 0.0, 0),
    "gr_flowers": ("grass", S, "plant", 0.9, ["brush", 0, 0], 0.0, 0), "gr_termite": ("grass", 0.06, "rock", 0, ["rock", 0.75, 2.2], 0.9, 1),
    "gr_kopje": ("grass", T, "rock", 0, ["rock", 0.85, 4.0], 3.4, 1), "gr_thorn": ("grass", 0.06, "plant", 0.35, ["brush", 0, 0], 0.7, 1),
    "gr_aloe": ("grass", S, "plant", 0.25, ["cactus", -0.45, 0], 0.4, 0),
    "we_cypress": ("wetland", T, "tree", 0.10, ["trunk", -1.2, 3.0], 1.4, 1), "we_willow": ("wetland", T, "tree", 0.2, ["trunk", -0.6, 3.0], 0.9, 1),
    "we_snag": ("wetland", 0.07, "tree", 0.02, ["trunk", -0.5, 3.0], 0.6, 1), "we_sedge": ("wetland", S, "plant", 0.9, ["brush", 0, 0], 0.3, 0),
    "we_cattail": ("wetland", S, "plant", 0.75, ["brush", 0, 0], 0.4, 0), "we_iris": ("wetland", S, "plant", 0.7, ["brush", 0, 0], 0.0, 0),
    "we_lily": ("wetland", S, "plant", 0.0, None, 0.0, 0),
    "co_palm": ("coast", T, "tree", 0.22, ["trunk", -0.3, 3.0], 0.5, 1), "co_palm_short": ("coast", T, "tree", 0.24, ["trunk", -0.3, 3.0], 0.5, 1),
    "co_seagrape": ("coast", 0.06, "plant", 0.4, ["brush", 0, 0], 1.0, 1), "co_beachgrass": ("coast", S, "plant", 0.95, ["brush", 0, 0], 0.0, 0),
    "co_drift": ("coast", 0.06, "prop", 0, ["rock", 0.4, 0.5], 0.8, 1), "co_tiderock": ("coast", 0.06, "rock", 0, ["rock", 0.75, 1.2], 1.5, 1),
    "co_stack": ("coast", 0.09, "rock", 0, ["rock", 0.85, 6.0], 3.4, 1), "co_shells": ("coast", S, "prop", 0, None, 0.0, 0),
    "ju_kapok": ("jungle", 0.09, "tree", 0.06, ["trunk", -1.8, 4.0], 2.2, 1), "ju_broad": ("jungle", T, "tree", 0.10, ["trunk", -0.6, 3.0], 0.9, 1),
    "ju_treefern": ("jungle", 0.06, "tree", 0.3, ["trunk", -0.3, 2.0], 0.4, 1), "ju_banana": ("jungle", 0.06, "tree", 0.35, ["brush", 0, 0], 0.7, 1),
    "ju_taro": ("jungle", S, "plant", 0.6, ["brush", 0, 0], 0.6, 0), "ju_heliconia": ("jungle", S, "plant", 0.7, ["brush", 0, 0], 0.4, 0),
    "ju_ferns": ("jungle", S, "plant", 0.8, ["brush", 0, 0], 0.3, 0), "ju_log": ("jungle", 0.06, "prop", 0, ["rock", 0.4, 0.9], 1.0, 1),
    "ju_bamboo": ("jungle", 0.07, "tree", 0.3, ["trunk", -0.9, 2.0], 0.9, 1),
    "la_columns": ("lava", 0.07, "rock", 0, ["rock", 0.85, 4.0], 3.0, 1), "la_spire": ("lava", 0.07, "rock", 0, ["rock", 0.8, 4.0], 2.0, 1),
    "la_ropes": ("lava", 0.06, "rock", 0, None, 0.0, 1), "la_scoria": ("lava", 0.06, "rock", 0, ["rock", 0.75, 1.4], 1.6, 1),
    "la_silversword": ("lava", S, "plant", 0.2, ["brush", 0, 0], 0.3, 0), "la_charred": ("lava", 0.07, "tree", 0.03, ["trunk", -0.3, 2.0], 0.4, 1),
    "la_vent": ("lava", 0.06, "rock", 0, ["rock", 0.8, 1.4], 1.7, 1), "la_fireweed": ("lava", S, "plant", 0.9, ["brush", 0, 0], 0.0, 0),
}
LAYS = ["sl_plates", "la_ropes", "co_shells", "we_lily"]      # lies on the ground: he walks over it


# ------------------------------------------------------------------ drawing
RIGHT = np.array([0.70711, 0.70711])     # game camera right / away on the ground (x, z)
FWD = np.array([0.70711, -0.70711])
SP, CP = math.sin(math.radians(35)), math.cos(math.radians(35))


def set_range(h):
    C.HGT[0] = h
    for m in C.MATS:
        for nd in m.node_tree.nodes:
            if nd.type == "MATH" and nd.operation == "DIVIDE" and nd.label != "keep":
                nd.inputs[1].default_value = h


def cam_to(loc, rot, wm, hm, wpx, hpx, ss):
    cam = bpy.context.scene.camera
    cam.location = loc
    cam.rotation_euler = rot
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = max(wm, hm)
    cam.data.clip_end = 300
    sc = bpy.context.scene
    sc.render.resolution_x = wpx * ss
    sc.render.resolution_y = hpx * ss


def draw(name, out, fine):
    land, mpp, kind, sway, body, fr, top = PIECES[name]
    for ob in list(bpy.data.objects):
        if ob.type != "CAMERA":
            bpy.data.objects.remove(ob, do_unlink=True)
    for me in list(bpy.data.meshes):
        bpy.data.meshes.remove(me)
    for m in list(bpy.data.materials):
        bpy.data.materials.remove(m)
    C.MATS.clear()
    C.HGT[0] = 1.0
    noise.seed_set(1)
    random.seed(1)
    globals()[name]()
    for m in C.MATS:
        grain(m, m.name.startswith("fir") and not m.name.startswith("firb"))          # (crowns have theirs already)
    # the beds' own divide must keep its period
    for m in C.MATS:
        for nd in m.node_tree.nodes:
            if nd.type == "MATH" and nd.operation == "DIVIDE" and abs(nd.inputs[1].default_value - 1.0) > 1e-6:
                nd.label = "keep"
    bpy.context.view_layer.update()
    sc = bpy.context.scene
    lo, hi = V((1e9,) * 3), V((-1e9,) * 3)
    u0 = v0 = 1e9
    u1 = v1 = -1e9
    for ob in sc.objects:
        if ob.type != "MESH":
            continue
        mw = ob.matrix_world
        for vt in ob.data.vertices:
            p = mw @ vt.co
            if p.z < -0.02:
                p.z = -0.02
            lo = V((min(lo.x, p.x), min(lo.y, p.y), min(lo.z, p.z)))
            hi = V((max(hi.x, p.x), max(hi.y, p.y), max(hi.z, p.z)))
            v = p.y * SP + p.z * CP
            u0, u1, v0, v1 = min(u0, p.x), max(u1, p.x), min(v0, v), max(v1, v)
    H = hi.z
    d = mpp / 3.0 if fine else mpp
    ss = 2 if fine else 3
    # whole coarse dots, so the fine picture and the coarse one share their grid
    cx0, cx1 = math.floor(u0 / mpp) - 1, math.ceil(u1 / mpp) + 1
    cy0, cy1 = math.floor(v0 / mpp) - 1, math.ceil(v1 / mpp) + 1
    k = 3 if fine else 1
    w, h = (cx1 - cx0) * k, (cy1 - cy0) * k
    # nothing below the ground shows: a holdout is not needed, the ground plane cuts it
    uc, vc = (cx0 + cx1) / 2 * mpp, (cy0 + cy1) / 2 * mpp
    up = V((0, SP, CP))
    view = V((0, CP, -SP))
    C.SS = ss
    set_range(H)
    cam_to(V((uc, 0, 0)) + up * vc - view * 90, (math.radians(55), 0, 0), w * d, h * d, w, h, ss)
    clip_ground(True)
    tmp = os.path.join(out, "_%s_%d.exr" % (name, os.getpid()))
    a, col, nv, hh = C.render_frame(sc, tmp)
    ac = a.reshape(h, ss, w, ss).mean(axis=(1, 3))
    on = ac >= 0.45
    cc = C.lin_to_srgb(C.box(col, a))
    rgba = np.zeros((h, w, 4), np.uint8)
    rgba[..., :3] = (cc * 255 + 0.5).astype(np.uint8)
    rgba[..., 3] = np.where(on, 255, 0)
    anchor = [float(-cx0 * k), float(cy1 * k)]
    if fine:
        np.savez_compressed(os.path.join(out, name + ".npz"), col=rgba, anchor=np.array(anchor))
        os.remove(tmp)
        print("FINE", name, w, h, flush=True)
        return
    nn = C.box(nv, a)
    hb = C.box(hh, a)
    nl = nn[..., :2] / np.maximum(np.linalg.norm(nn, axis=2, keepdims=True), 1e-6)
    nh = np.zeros((h, w, 4), np.uint8)
    nh[..., 0] = np.clip((nl[..., 0] * 0.5 + 0.5) * 255 + 0.5, 0, 255)
    nh[..., 1] = np.clip((nl[..., 1] * 0.5 + 0.5) * 255 + 0.5, 0, 255)
    nh[..., 2] = np.clip(hb * 255 + 0.5, 0, 255)
    nh[..., 3] = 255
    card = np.zeros((0, 0, 4), np.uint8)
    size = 0.0
    if top:
        R = max(abs(lo.x), abs(hi.x), abs(lo.y), abs(hi.y)) * 1.0
        tm = 0.08 if R < 5 else 0.12
        n = int(math.ceil(R * 1.45 * 2 / tm / 2)) * 2      # (turned 45 degrees into the game's axes)
        size = n * tm
        planes = []
        for upw in (True, False):
            cam_to((0, 0, 90 if upw else -90), (0 if upw else math.pi, 0, 0), size, size, n, n, 2)
            C.set_mode(2)
            sc.render.filepath = tmp
            bpy.ops.render.render(write_still=True)
            px = C.read_exr(tmp)
            al = px[..., 3]
            hv = px[..., 0] / np.maximum(al, 1e-6)
            am = al.reshape(n, 2, n, 2).mean(axis=(1, 3))
            hm = np.where(al > 0.5, hv, 0.0).reshape(n, 2, n, 2).max(axis=(1, 3)) if upw else np.where(al > 0.5, hv, 9.0).reshape(n, 2, n, 2).min(axis=(1, 3))
            if not upw:
                hm, am = hm[:, ::-1], am[:, ::-1]
            planes.append((hm, am))
        (ht, at), (hl, alow) = planes
        c = (np.arange(n) + 0.5 - n / 2) * tm
        X, Z = np.meshgrid(c, c)
        bi = np.clip(np.round((X * RIGHT[0] + Z * RIGHT[1]) / tm + n / 2 - 0.5).astype(int), 0, n - 1)
        bj = np.clip(np.round(n / 2 - 0.5 - (X * FWD[0] + Z * FWD[1]) / tm).astype(int), 0, n - 1)
        cov = at[bj, bi] > 0.4
        Hh = np.where(cov, ht[bj, bi], 0.0)
        Lo = np.where(cov & (alow[bj, bi] > 0.4), np.minimum(hl[bj, bi], Hh), 0.0)
        card = np.zeros((n, n, 4), np.uint8)
        card[..., 0] = np.clip(Hh * 255.0, 0, 255).astype(np.uint8)
        card[..., 1] = np.clip(Lo * 255.0, 0, 255).astype(np.uint8)
        card[..., 3] = np.where(cov & (Hh * H > 0.05), 255, 0).astype(np.uint8)
    np.savez_compressed(os.path.join(out, name + ".npz"), col=rgba, nh=nh, anchor=np.array(anchor), h=H, card=card, card_m=size)
    os.remove(tmp)
    print("DREW", name, w, "x", h, "tall %.1f" % H, "edge", int(on[0].sum() + on[-1].sum() + on[:, 0].sum() + on[:, -1].sum()), flush=True)


def clip_ground(on):
    """what lies under the ground is not drawn: every paint turns clear below it"""
    for m in C.MATS:
        nt = m.node_tree
        o = nt.nodes["Material Output"]
        last = [k.from_socket for k in nt.links if k.to_node == o and k.to_socket.name == "Surface"][0]
        g = nt.nodes.new("ShaderNodeNewGeometry")
        s = nt.nodes.new("ShaderNodeSeparateXYZ")
        nt.links.new(g.outputs["Position"], s.inputs[0])
        lt = nt.nodes.new("ShaderNodeMath")
        lt.operation = "LESS_THAN"
        lt.inputs[1].default_value = -0.02
        nt.links.new(s.outputs["Z"], lt.inputs[0])
        tr = nt.nodes.new("ShaderNodeBsdfTransparent")
        mx = nt.nodes.new("ShaderNodeMixShader")
        nt.links.new(lt.outputs[0], mx.inputs[0])
        nt.links.new(last, mx.inputs[1])
        nt.links.new(tr.outputs[0], mx.inputs[2])
        nt.links.new(mx.outputs[0], o.inputs["Surface"])


def main():
    args = C.script_args()
    out = args[0]
    os.makedirs(out, exist_ok=True)
    want = args[1:]
    fine = os.environ.get("FINE", "") == "1"
    sc = C.reset()
    sc.cycles.transparent_max_bounces = 16
    cd = bpy.data.cameras.new("cam")
    cam = bpy.data.objects.new("cam", cd)
    sc.collection.objects.link(cam)
    sc.camera = cam
    for n, p in PIECES.items():
        if want and n not in want and p[0] not in want:
            continue
        draw(n, out, fine)


if __name__ == "__main__":
    main()
