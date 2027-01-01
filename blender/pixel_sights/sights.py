"""The small sights of a planet's lands (01-01, Grigor: "waterfalls, volcanic places, winding rivers, canyons ... Small
regular ones too"). Each is one function: a little piece of land, drawn as heights, water and ground on 256 x 256 texels.
The game deals them out over the lands by itself (pixel/planet/sights.gd).
python3 blender/pixel_sights/sights.py [name ...]   -> godot-game/game/pixel/sights/<name>.bin and sights.json
x runs to the right of the picture and y up it, away from the camera: a cliff that should be seen faces down (-y)."""
import os, sys, json
import numpy as np
from lib import *
sys.modules["sights"] = sys.modules[__name__]
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../godot-game/game/pixel/sights/")
S = {}


def sight(name, size, lands, **kw):
    def deco(f):
        S[f.__name__] = dict(name=name, size=size, lands=lands, make=f, **kw)
        return f
    return deco


def cliff_hill(t, tall, front, wide=0.8, back=0.85, wob=10.0, seed_dx=0.0, steep=2.8, notch=None):
    """a rise whose near side breaks off as a cliff along y = front(x) and whose back runs out softly"""
    f = front + t.fbm(t.size * 0.16, 4, 0.55, seed_dx) * wob + t.fbm(t.size * 0.035, 3, 0.55, 50 + seed_dx) * wob * 0.28
    if notch is not None:
        f = f + notch
    d = t.y - f                                             # over 0: on top
    top = sm(-steep, steep, d)
    u = np.hypot(t.x / (t.R * wide), np.maximum(d, 0) / (t.R * back))
    return tall * top * (1 - sm(0.25, 1.0, u)), d


def blocks(t, h, n, where, lo=0.7, hi=2.3, flat=0.8):
    """boulders: where(rng) -> (x, y) or None"""
    for k in range(n):
        q = where(t.rng)
        if q is None:
            continue
        r = t.rng.uniform(lo, hi)
        s, a = t.rng.uniform(0.8, 1.35), t.rng.uniform(0, 3.14)
        u = ((t.x - q[0]) * np.cos(a) + (t.y - q[1]) * np.sin(a)) / (r * s)
        v = ((t.y - q[1]) * np.cos(a) - (t.x - q[0]) * np.sin(a)) / r
        e = np.hypot(u, v)
        h = h + np.where(e < 1, r * flat * np.sqrt(np.maximum(1 - e ** 2.6, 0)), 0)
    return h


def bed(t, h, sd, lvl, bank=9.0):
    """lets the ground come down to water: sd = metres outside its edge"""
    return mix(np.minimum(h, lvl + 0.10 + 0.05 * np.maximum(sd, 0)), h, sm(0.5, bank, sd))


WOODS = {"forest": 3, "high": 3, "jungle": 2.4, "grass": 0.8, "wetland": 0.3}


@sight("Creek fall", 230, WOODS, seed=3, c1="77705f", kind=1, open=[0, -12, 34])
def falls(t):
    """a brook drops over a rock step into its own pool"""
    brook = curve([(30, 98), (12, 72), (17, 50), (3, 26), (0, 8), (0, -3), (0, -9)], 0.5)
    low = curve([(0, -9), (1, -16), (-6, -31), (-26, -46), (-30, -66), (-12, -86)], 0.5)
    db, sb, _, _ = t.line(brook)
    dl, sl, _, _ = t.line(low)
    top_h = 12.5
    rise, d = cliff_hill(t, top_h, 3.0 + 7 * (np.abs(t.x) / 60) ** 1.5, 0.92, 0.95, 12.0, notch=-6.0 * np.exp(-(t.x / 9.0) ** 2))
    h = rise + t.fbm(60, 4) * 2.2 * (1 - t.fade())
    bw = 2.9 * sm(0.0, 0.22, sb) + 0.3 + 0.5 * t.fbm(7, 2)
    lip = rise - 1.0 * sm(-2, 3, d)
    h = np.where(t.y > -8, bed(t, h, db - bw, lip, 7.0), h)
    pr = np.hypot(t.x * 0.80, t.y + 11.0) - 10.5 + t.fbm(14, 2) * 2.4
    sd = np.minimum(pr, dl - 2.6 * (1 - 0.9 * sm(0.75, 1.0, sl)))
    low_y = -1.2 - 0.5 * sl
    low_side = t.y < 1
    h = np.where(d < 2, np.where(low_side, mix(low_y + 0.1 + 0.05 * np.maximum(sd, 0), h, sm(0.5, 13, sd)), h), h)
    h = blocks(t, h, 34, lambda r: (lambda x: (x, r.uniform(-15, -4) - abs(x) * 0.06) if abs(x) > 8 else None)(r.uniform(-62, 62)), 0.8, 2.6)
    t.h = h * (1 - t.fade(0.8, 1.0))
    pool = np.where(sd < 0, np.minimum(-sd * 0.55, 3.2), -9)
    chute = np.where(t.y > -12, (bw + 0.4 * sm(3, -3, d) - db) * 0.6, -9)
    surf = np.where(sd < 0, np.maximum(low_y, rise * sm(-3.2, 0, d)), np.maximum(rise - 0.75, low_y))
    t.pool(np.maximum(pool, chute), np.maximum(surf, low_y))
    t.mat = np.where(t.wet > 0, np.clip(1.15 - np.hypot(t.x / 9, (t.y + 9) / 8), 0, 1), 0)      # where it foams
    t.fx = [["mist", 0, -8, 1.0, 7]]


@sight("Stepped cascade", 250, {"forest": 2, "high": 2.4, "jungle": 1.6, "snow": 0.3}, seed=21, c1="77705f", kind=1, open=[0, -4, 42], rough=20)
def cascade(t):
    """water comes down a hillside from basin to basin"""
    p = curve([(-20, 88), (-26, 62), (-8, 44), (12, 30), (10, 12), (-12, -4), (-16, -22), (6, -38), (16, -58), (4, -84)], 0.5)
    d, s, _, _ = t.line(p)
    hill = 27.0 * sm(-62, 70, t.y + t.fbm(60, 3) * 16) * (1 - t.fade(0.45, 0.98))
    n = 7
    # the ways down: wide basins with a rock sill between them
    st = s * n
    k = np.floor(st)
    f = st - k
    ys = 27.0 * sm(-62, 70, np.array([p[int(min(i / n, 1) * (len(p) - 1)), 1] for i in range(n + 2)])) * 0.97
    lv = ys[np.clip(k.astype(int), 0, n)] * (1 - sm(0.90, 1.0, f)) + ys[np.clip(k.astype(int) + 1, 0, n + 1)] * sm(0.90, 1.0, f)
    lv = lv - 1.2
    w = (2.0 + 5.5 * np.sin(np.pi * np.clip(f / 0.92, 0, 1)) ** 0.8) * sm(0, 0.10, s) * (1 - sm(0.9, 1.0, s)) + 0.6 * t.fbm(9, 2)
    sd = d - w
    h = hill + t.fbm(36, 4) * 2.4 * (1 - t.fade())
    h = mix(lv + 0.25 + 0.10 * np.maximum(sd, 0), h, sm(0.5, 12, sd))
    h = blocks(t, h, 60, lambda r: (lambda i: (p[i, 0] + r.choice([-1, 1]) * r.uniform(5, 13), p[i, 1] + r.uniform(-5, 5)))(r.integers(0, len(p))), 0.7, 2.2)
    t.h = np.where(sd < 0.5, np.minimum(h, lv + 0.3), h) * (1 - t.fade(0.82, 1.0))
    t.pool(np.where(sd < 0.4, -sd * 0.6, -9), lv + 0 * t.x)
    t.mat = np.where(t.wet > 0, sm(0.86, 0.93, f) * 0.5 + sm(0.16, 0.0, f) * 0.75, 0) * (s > 0.12) * (s < 0.97)


@sight("Tarn", 210, {"high": 2.2, "forest": 1.8, "grass": 1.8, "wetland": 1.5, "snow": 0.8, "jungle": 0.8}, seed=24, open=[0, -10, 30])
def tarn(t):
    """a still pond in a hollow, with a rock or two standing in it"""
    w = np.hypot(t.x * 0.78, t.y * 1.12) + t.fbm(52, 3) * 20 + t.fbm(15, 2) * 3.5
    sd = w - 38.0
    isle = np.hypot(t.x - 14, t.y - 6) + t.fbm(9, 3) * 2.2
    sd = np.maximum(sd, 6.5 - isle)
    ring = 3.2 * np.exp(-((sd - 22) / 13.0) ** 2) * (0.6 + 0.8 * sm(-30, 40, t.y))
    h = t.fbm(44, 4) * 2.2 * (1 - t.fade()) + ring
    h = bed(t, h, sd, -0.9, 11.0)
    h = np.where(isle < 7.5, np.maximum(h, -0.9 + 2.1 * (1 - (isle / 7.5) ** 2)), h)
    h = blocks(t, h, 16, lambda r: (lambda a, q: (np.cos(a) * q * 1.25, np.sin(a) * q * 0.9))(r.uniform(0, 6.28), r.uniform(36, 50)), 0.8, 2.3)
    t.h = h * (1 - t.fade(0.8, 1.0))
    t.pool(np.where(sd < 0.3, np.minimum(-sd * 0.22, 3.2), -9), np.full_like(h, -0.9))


@sight("Oxbow lake", 300, {"grass": 2.2, "wetland": 2.0, "jungle": 0.7, "forest": 0.5}, seed=26, open=[0, -20, 30])
def oxbow(t):
    """a bend the river left behind"""
    p = curve([(-78, 40), (-50, 6), (-34, -38), (4, -60), (42, -36), (46, 6), (24, 40), (-2, 52)], 0.5)
    d, s, _, sgn = t.line(p)
    sd = d - (9.5 * np.sin(np.pi * np.clip(s * 0.96 + 0.02, 0, 1)) ** 0.45) + t.fbm(20, 3) * 2.2
    h = t.fbm(50, 3) * 1.6 * (1 - t.fade())
    h += 1.5 * np.exp(-((sd - 9) / 6.0) ** 2) * (sgn < 0) + 0.5 * np.sin(sd / 4.4) * np.exp(-sd / 20.0) * (sd > 0) * (sgn > 0)
    t.h = bed(t, h, sd, -0.8, 7.0) * (1 - t.fade(0.8, 1.0))
    t.pool(np.where(sd < 0.3, np.minimum(-sd * 0.28, 2.2), -9), np.full_like(h, -0.8))


@sight("Gorge", 360, {"high": 2.0, "forest": 1.8, "grass": 0.9, "jungle": 0.7}, seed=29, rough=18, open=[0, -10, 40])
def gorge(t):
    """a cleft the water sawed through the rock, with a way down at both ends"""
    p = curve([(-150, 10), (-104, 26), (-66, 2), (-30, -16), (10, 6), (44, 20), (82, -2), (116, -22), (150, -8)], 0.5)
    d, s, _, sgn = t.line(p)
    deep = 21.0 * sm(0.03, 0.24, s) * (1 - sm(0.76, 0.97, s))
    half = 12.0 + 4.0 * t.fbm(38, 3) + 2.2 * t.fbm(10, 3)
    wall = 1 - sm(-2.8, 2.8, d - half)
    shelf = (1 - sm(-2.6, 2.6, d - half - 7 - 4 * t.fbm(22, 2))) * 0.30
    lip = 4.0 * sm(0.1, 0.3, s) * (1 - sm(0.7, 0.9, s)) * (1 - sm(20, 76, d))
    h = t.fbm(50, 4) * 2.0 * (1 - t.fade()) + lip - (deep + lip) * np.maximum(wall, shelf)
    cw = 3.4 + 1.2 * t.fbm(14, 2)
    lvl = -deep + 0.2 - 0.4 * s
    sd = d - cw * sm(0.06, 0.2, s) * (1 - sm(0.85, 0.96, s))
    h = np.where(wall > 0.3, bed(t, h + 0.6 * t.fbm(6, 2), sd, lvl, 4.0), h)
    h = blocks(t, h, 46, lambda r: (lambda i: (p[i, 0] + r.choice([-1, 1]) * r.uniform(5, 10), p[i, 1] + r.uniform(-7, 7)))(r.integers(80, len(p) - 80)), 0.7, 2.4)
    t.h = h * (1 - t.fade(0.84, 1.0))
    t.pool(np.where(sd < 0.3, np.minimum(-sd * 0.5, 1.2), -9), lvl + 0 * t.x)


@sight("Slot canyon", 380, {"canyon": 3.0, "desert": 1.3}, seed=31, rough=34, kind=13, open=[0, 0, 30])
def slot(t):
    """a narrow dry canyon whose floor can be walked from end to end"""
    p = curve([(-160, -28), (-118, -8), (-92, 24), (-52, 22), (-30, -14), (8, -26), (36, 6), (70, 28), (104, 8), (130, -22), (160, -30)], 0.5)
    q = curve([(-30, -14), (-22, 30), (-38, 62), (-18, 96)], 0.5)
    d, s, _, _ = t.line(p)
    d2, s2, _, _ = t.line(q)
    deep = 27.0 * sm(0.0, 0.16, s) * (1 - sm(0.84, 1.0, s))
    dp2 = 25.0 * (1 - sm(0.55, 1.0, s2))
    wob = 3.6 * t.fbm(30, 3) + 1.6 * t.fbm(8, 3)
    a = 1 - sm(-2.8, 2.8, d - 8.0 - wob)
    b = 1 - sm(-2.8, 2.8, d2 - 6.0 - wob)
    sh = (1 - sm(-3, 3, d - 15 - 2 * wob)) * 0.36
    up = 9.0 * (1 - t.fade(0.35, 0.92))                     # the land it cuts stands a little higher
    h = up + t.fbm(60, 4) * 2.6 * (1 - t.fade())
    low = np.minimum(up - (deep + up) * np.maximum(a, sh), up - (dp2 + up) * b)
    cut = np.maximum(np.maximum(a, sh), b)
    h = np.where(cut > 0.004, np.minimum(h, low + 0.5 * t.fbm(7, 2) * cut), h)
    h = blocks(t, h, 30, lambda r: (lambda i: (p[i, 0] + r.uniform(-7, 7), p[i, 1] + r.uniform(-7, 7)))(r.integers(80, len(p) - 80)), 0.7, 2.0)
    t.h = h * (1 - t.fade(0.84, 1.0))


@sight("Oasis", 260, {"dunes": 3.0, "desert": 1.2, "salt": 0.4}, seed=34, rough=30, grow=True, c1="6f8a42", c2="8a8f4a", kind=14, open=[0, -14, 24])
def oasis(t):
    """water between the dunes, and everything green that could reach it"""
    w = np.hypot(t.x * 0.72, t.y * 1.2) + t.fbm(46, 3) * 13
    sd = w - 24.0
    dune = 11.0 * sm(44, 78, t.r + 16 * t.fbm(60, 3)) * (0.5 + 0.5 * np.cos(np.arctan2(t.y, t.x) - 1.4))
    f = ((t.x * 0.35 + t.y + 9 * t.fbm(70, 2)) / 46.0) % 1.0
    dune *= 0.55 + 0.9 * sm(0, 0.7, f) * (1 - sm(0.7, 1.0, f))
    h = dune + t.fbm(40, 3) * 1.2
    t.h = bed(t, h, sd, -1.0, 16.0) * (1 - t.fade(0.78, 1.0))
    t.pool(np.where(sd < 0.3, np.minimum(-sd * 0.24, 2.2), -9), np.full_like(h, -1.0))
    t.mat = (1 - sm(6, 24, sd + 12 * t.fbm(13, 3))) * 0.9 * (sd > 0)
    for k in range(34):
        a, q = t.rng.uniform(0, 6.28), t.rng.uniform(27, 48)
        x, y = np.cos(a) * q * 1.35, np.sin(a) * q * 0.85
        if y < -14 and abs(x) < 20:
            continue
        t.spots.append([t.rng.choice(["co_palm", "co_palm", "co_palm_short", "dn_tamarisk", "we_cattail"]), x, y, round(t.rng.uniform(0.8, 1.2), 2)])


@sight("Great dune", 440, {"dunes": 3.0}, seed=37, rough=34, kind=14, c1="ecc084")
def dune(t):
    """a crescent of sand as high as a tower, sharp along its crest"""
    a = 0.42
    u, v = t.x * np.cos(a) + t.y * np.sin(a), t.y * np.cos(a) - t.x * np.sin(a)
    v = -v + 0.0042 * u ** 2 - 30                             # the horns run ahead, towards the camera: its steep side is the one seen
    ridge = 36.0 * np.exp(-(u / 96.0) ** 2) * (1 + 0.16 * t.fbm(80, 2))
    back = np.clip(1 + (v - 0) / 128.0, 0, 1)
    face = np.clip(1 - v / (ridge * 1.75 + 2), 0, 1)
    h = ridge * np.where(v < 0, sm(0, 1, back) ** 1.1, face)
    h = gaussian_filter(h, 0.8)
    t.h = (h + t.fbm(70, 2) * 1.5) * (1 - t.fade(0.8, 1.0))


@sight("Brine pools", 280, {"salt": 4.0, "desert": 0.25}, seed=40, liquid="brine", rough=6, c1="f0ece6", c2="d77f86", kind=7)
def brine(t):
    """salt water of every colour in round white bowls"""
    sd = np.full_like(t.x, 99.0)
    tone = np.zeros_like(t.x)
    ps = []
    for k in range(400):
        x, y, r = t.rng.uniform(-88, 88), t.rng.uniform(-88, 88), t.rng.choice([5, 7, 9, 13, 18, 24]) * t.rng.uniform(0.8, 1.15)
        if np.hypot(x, y) + r > 100 or any(np.hypot(x - a, y - b) < r + q + 3.0 for a, b, q in ps):
            continue
        ps.append((x, y, r))
        if len(ps) > 24:
            break
    hue = [0.05, 0.3, 0.55, 0.8, 1.0, 0.2, 0.7, 0.45]
    for k, (x, y, r) in enumerate(ps):
        e = np.hypot(t.x - x, t.y - y) + t.fbm(11, 2, 0.5, x) * r * 0.16 - r
        tone = np.where(e < sd, hue[k % len(hue)], tone)
        sd = np.minimum(sd, e)
    h = 0.55 * np.exp(-((sd - 1.3) / 1.0) ** 2) + t.fbm(50, 2) * 0.3
    h = np.where(sd < 0.4, -0.25, h)
    t.h = h * (1 - t.fade(0.84, 1.0))
    t.pool(np.where(sd < 0.2, np.minimum(-sd * 0.16, 1.5) + 0.05, -9), np.full_like(h, -0.15))
    t.mat = np.where(sd < 0.9, tone, np.exp(-np.maximum(sd, 0) / 5.0) * (1 - t.fade(0.7, 0.9)))      # (in a pool: its own colour)


@sight("Crevasses", 330, {"snow": 2.6}, seed=43, rough=22, kind=8, open=[0, 0, 60])
def crevasse(t):
    """the ice has torn open: blue clefts side by side, with bridges of snow"""
    swell = 6.0 * np.exp(-(t.r / 110.0) ** 2)
    h = swell + t.fbm(70, 3) * 1.5
    cut = np.zeros_like(h)
    for k, y0 in enumerate([-66, -42, -17, 9, 33, 60]):
        L = 88 * np.sqrt(max(0.15, 1 - (y0 / 92.0) ** 2))
        x0 = t.rng.uniform(-16, 16)
        y = y0 + 13 * np.sin((t.x - x0) / 62.0) + t.fbm(34, 3, 0.5, k * 40) * 6
        e = np.clip(1 - ((t.x - x0) / L) ** 2, 0, 1)
        w = (2.2 + 4.8 * t.rng.random()) * e ** 0.6 * (1 + 0.5 * t.fbm(18, 2, 0.5, k * 90))
        br = np.ones_like(h)
        for b in range(2):
            bx = t.rng.uniform(-L * 0.7, L * 0.7)
            br = np.minimum(br, sm(2.0, 5.0, np.abs(t.x - bx)))
        cut = np.maximum(cut, (1 - sm(w - 2.4, w + 1.4, np.abs(t.y - y))) * sm(0, 0.15, e) * (0.15 + 0.85 * br))
    t.h = (h - 17.0 * cut) * (1 - t.fade(0.84, 1.0))


@sight("Frozen fall", 250, {"snow": 2.4}, seed=46, rough=20, liquid="ice", c1="9cc4dc", kind=9, open=[0, -14, 44])
def icefall(t):
    """a waterfall the cold has caught"""
    rise, d = cliff_hill(t, 19.0, 6.0 + 9 * (np.abs(t.x) / 70) ** 1.5, 0.92, 0.9, 13.0)
    h = rise + t.fbm(50, 4) * 1.6 * (1 - t.fade())
    band = 30 + 7 * t.fbm(20, 2) - np.abs(t.x + 3)
    fluting = np.abs(t.nz.n(t.x / 2.6, t.y / 40.0)) * 2.2
    on = sm(0, 4, band) * sm(-10, -4, d) * (1 - sm(3, 9, d))
    foot = np.hypot(t.x / 2.4, t.y + 9.0) - 13 + t.fbm(16, 2) * 3
    h = np.where(d < 3, mix(h, np.maximum(h, 3.5 * sm(9, -4, foot)), sm(8, 0, foot)), h)
    t.h = (h + fluting * on) * (1 - t.fade(0.82, 1.0))
    t.pool(np.where((on > 0.3), on * 2.0, -9), t.h)
    t.pool(np.where(foot < 0, np.minimum(-foot * 0.3, 2.0), -9), t.h)


@sight("Lava creek", 380, {"lava": 3.2}, seed=49, rough=26, liquid="lava", c1="2b2224", c2="4a2a22", kind=2)
def lavacreek(t):
    """lava wells up in a small vent and winds away between banks it built itself"""
    p = curve([(70, 104), (58, 82), (30, 72), (16, 50), (34, 26), (22, 2), (-16, -6), (-32, -28), (-14, -52), (-26, -78), (-62, -98), (-70, -128)], 0.5)
    p = p[:int(len(p) * 0.94)]
    d, s, _, _ = t.line(p)
    hill = 20.0 * np.exp(-(np.hypot(t.x - 66, t.y - 98) / 62.0) ** 2) + 11.0 * (1 - s) * (1 - sm(20, 96, d))
    w = (3.4 + 2.2 * np.sin(s * 21.0) * 0.5 + 1.6 * t.fbm(16, 2)) * (1 - 0.62 * sm(0.72, 1.0, s)) + 5.0 * np.exp(-((s - 0.02) / 0.05) ** 2) + 6.0 * np.exp(-((s - 0.55) / 0.035) ** 2)
    sd = d - w
    crest = p[:, 0] * 0 + 0
    lvl = 11.0 * (1 - s) ** 1.1 + 20.0 * np.exp(-((p[(s * (len(p) - 1)).astype(int), 0] - 66) ** 2 + (p[(s * (len(p) - 1)).astype(int), 1] - 98) ** 2) / 62.0 ** 2) * 0.86
    lev = lvl + 1.7 * np.exp(-((sd - 3.0) / 2.6) ** 2) * (1 - sm(0.9, 1.0, s))
    crust = t.ridge(13, 3) * 1.1 * (1 - sm(16, 60, sd)) * sm(3, 8, sd)
    h = np.maximum(mix(lev, hill + t.fbm(40, 4) * 2.0, sm(3, 22, sd)), 0) + crust
    t.h = np.where(sd < 0.5, lvl + 0.15, h) * (1 - t.fade(0.84, 1.0))
    t.pool(np.where(sd < 0.3, -sd * 0.6, -9), lvl + 0 * t.x)
    t.mat = (1 - sm(14, 62, sd + 22 * t.fbm(20, 3))) * (1 - t.fade(0.72, 0.9))
    t.fx = [["smoke", 66, 98, 2.0, 7], ["sparks", 66, 98, 1.0, 5]]


@sight("Mud pots", 170, {"lava": 1.6, "high": 0.4, "wetland": 0.5, "snow": 0.4}, seed=52, liquid="mud", rough=8, c1="c9bda4", c2="9c6b41", kind=10)
def mudpots(t):
    """grey mud that boils in its own bowls, and holes that breathe steam"""
    sd = np.full_like(t.x, 99.0)
    h = t.fbm(30, 3) * 0.9
    ps = []
    for k in range(300):
        x, y, r = t.rng.uniform(-50, 50), t.rng.uniform(-50, 50), t.rng.uniform(1.8, 7.0)
        if np.hypot(x, y) + r > 56 or any(np.hypot(x - a, y - b) < r + q + 2.5 for a, b, q in ps):
            continue
        ps.append((x, y, r))
        if len(ps) > 15:
            break
    for x, y, r in ps:
        e = np.hypot(t.x - x, t.y - y) + t.fbm(8, 2, 0.5, x) * 1.2 - r
        h += 0.9 * np.exp(-((e - 1.0) / 1.5) ** 2)
        sd = np.minimum(sd, e)
    for k in range(5):
        a = t.rng.uniform(0, 6.28)
        x, y = np.cos(a) * t.rng.uniform(20, 54), np.sin(a) * t.rng.uniform(20, 54)
        h += 1.9 * np.exp(-(np.hypot(t.x - x, t.y - y) / 3.6) ** 2)
        t.fx.append(["steam", x, y, 1.8, 3.0])
    t.h = np.where(sd < 0.3, -0.1, h) * (1 - t.fade(0.8, 1.0))
    t.pool(np.where(sd < 0.2, np.minimum(-sd * 0.3, 1.2) + 0.05, -9), np.full_like(h, 0.0))
    t.mat = (1 - sm(0.42, 0.78, t.r / t.R + 0.22 * t.fbm(18, 3))) * 0.95
    t.fx += [["steam", x, y, 0.2, 2.5] for x, y, r in ps if r > 5]


@sight("Basalt steps", 260, {"lava": 2.0, "high": 0.8, "grass": 0.3}, seed=55, rough=24, kind=11, c1="7c7880", c2="6a5f5c", open=[0, -14, 44])
def columns(t):
    """a cliff of six-sided columns, broken off at every height"""
    size = 3.4
    # the cells they stand in
    gx, gy = t.x / size, t.y / (size * 0.866)
    row = np.round(gy)
    best = np.full_like(t.x, 99.0)
    cx = np.zeros_like(t.x); cy = np.zeros_like(t.x)
    for dj in (-1, 0, 1):
        r = row + dj
        c = np.round(gx - 0.5 * (r % 2)) + 0.5 * (r % 2)
        for di in (-1, 0, 1):
            X, Y = (c + di) * size, r * size * 0.866
            e = np.hypot(t.x - X, t.y - Y)
            m = e < best
            best = np.where(m, e, best); cx = np.where(m, X, cx); cy = np.where(m, Y, cy)
    f = 2 + 8 * (np.abs(cx) / 70) ** 1.6 + t.nz.fbm(cx, cy, 44, 3) * 13
    d = cy - f
    jit = t.nz.n(cx * 0.37 + 9, cy * 0.41)
    st = 17.0 * np.clip((d + 11) / 15.0 + jit * 0.34, 0, 1)
    st = np.round(st / 1.7) * 1.7
    u = np.hypot(cx / (t.R * 0.9), np.maximum(d, 0) / (t.R * 0.9))
    top = st * (1 - sm(0.25, 1.0, u))
    smooth = gaussian_filter(top, 3)
    h = mix(top, smooth, sm(8, 26, d))
    t.h = (h + t.fbm(40, 3) * 1.0 * (1 - t.fade())) * (1 - t.fade(0.84, 1.0))
    t.h = gaussian_filter(t.h, 0.45)
    t.mat = (1 - sm(6, 22, np.abs(d + 8))) * 0.8


@sight("White terraces", 260, {"high": 0.9, "desert": 0.5, "canyon": 0.5, "jungle": 0.5, "snow": 0.4, "lava": 0.5}, seed=58, rough=18, liquid="milk", c1="efe9dc", c2="d9b98c", kind=12, open=[0, -10, 52])
def terraces(t):
    """warm water has built a white stair of bowls down the hill, each brim full"""
    def hill(x, y):
        return 20.0 * sm(-54, 50, y - 0.0035 * x ** 2)
    base = hill(t.x, t.y) + 2.2 * t.fbm(40, 3)
    ps = []
    for j, y0 in enumerate(np.arange(-46, 62, 6.2)):
        for i in range(-7, 8):
            x, y = (i + 0.5 * (j % 2)) * 13.0 + t.rng.uniform(-3, 3), y0 + t.rng.uniform(-1.8, 1.8)
            if np.hypot(x / 60, (y - 4) / 56) < 1.0 - 0.18 * t.rng.random():
                ps.append((hill(x, y - 5) + t.rng.uniform(-0.25, 0.25), x, y, t.rng.uniform(6.6, 10.5)))
    lv, sd = np.full_like(t.x, -99.0), np.full_like(t.x, -99.0)
    wob = t.fbm(7, 2)
    for L, x, y, r in sorted(ps):                              # the higher bowl lies over the lower one's back wall
        e = r * (1 + 0.16 * wob) - np.hypot((t.x - x) / 1.25, t.y - y)
        on = e > 0
        lv[on], sd[on] = L, e[on]
    into = lv > -50
    far = distance_transform_edt(into) * t.tex
    out = distance_transform_edt(~into) * t.tex
    skirt = np.exp(-out / 7.0)
    h = np.where(into, lv + 0.34 * np.exp(-((sd - 0.7) / 0.55) ** 2), base)
    t.h = h * (1 - t.fade(0.84, 1.0))
    t.pool(np.where(into & (sd > 1.35) & (far > 1.6), np.minimum((sd - 1.3) * 0.55, 1.5), -9), lv + 0.16)
    t.mat = np.maximum(into * 1.0, skirt)
    t.fx = [["steam", 0, 44, 20.0, 6]]


@sight("Hoodoo garden", 260, {"canyon": 2.2, "desert": 0.9}, seed=61, rough=22, open=[0, 0, 70])
def hoodoos(t):
    """needles of soft rock under hats of hard rock"""
    fins = t.ridge(46, 3) * sm(0.2, 0.7, t.ridge(46, 3)) * 7.0
    t.h = (fins + t.fbm(20, 3) * 0.8) * (1 - t.fade(0.4, 0.95))
    ps = []
    for k in range(500):
        a, q = t.rng.uniform(0, 6.28), 88 * t.rng.random() ** 0.62
        x, y = np.cos(a) * q, np.sin(a) * q
        if any(np.hypot(x - a_, y - b_) < 8 for a_, b_ in ps):
            continue
        ps.append((x, y))
        t.spots.append([t.rng.choice(["cn_pinnacle", "cn_pinnacle", "cn_pinnacle", "hoodoo", "nat_hoodoo"]), x, y, round(t.rng.uniform(0.7, 1.35), 2)])
        if len(ps) > 62:
            break


@sight("Stone arch", 210, {"canyon": 1.6, "desert": 1.4}, seed=64, rough=16, open=[0, 0, 60])
def arch(t):
    """a window the wind has worn through a fin of rock"""
    fin = np.exp(-((t.y + 0.16 * t.x) / 15.0) ** 2) * sm(74, 34, np.abs(t.x)) * sm(8, 24, np.abs(t.x)) * 8.0
    h = fin * (1 + 0.5 * t.fbm(13, 3)) + t.fbm(40, 3) * 1.6 + 1.6 * np.exp(-(t.r / 34.0) ** 2)
    t.h = h * (1 - t.fade(0.8, 1.0))
    t.spots = [["rock_arch", 0, 0, 1.15], ["cn_boulders", -24, -9, 1.1], ["cn_boulders", 21, -11, 0.9], ["cn_ledge", -40, 2, 1.2], ["cn_ledge", 38, -2, 1.1], ["split_rock", 9, -18, 1.0]]


@sight("Cinder cone", 340, {"lava": 2.6, "desert": 0.3}, seed=5, c1="4b3d3b", c2="7a4031", kind=2, rough=30, liquid="lava", open=[0, 0, 62])
def cone(t):
    """a young cinder cone, its rim lowest on one side"""
    a = np.arctan2(t.y, t.x)
    r = t.r * (1 + 0.10 * t.fbm(90, 3))
    R0, rim = 122.0, 25.0
    h = 56.0 * np.clip((R0 - r) / (R0 - rim), 0, 1) ** 1.22
    side = np.cos(a + 1.15) * 0.5 + 0.5
    lip = 56.0 - 15.0 * side ** 3 + 2.4 * t.fbm(30, 3)
    bowl = lip - 25.0 * (1 - np.clip(r / rim, 0, 1) ** 2.0)
    h = np.where(r < rim, np.minimum(bowl, h + 2), np.minimum(h, lip - (r - rim) * 0.02))
    h = gaussian_filter(h, 1.2)
    gul = t.nz.ridge(a * 2.9 + 0.5 * t.fbm(60, 2), np.log(np.maximum(t.r, 8)) * 0.8, 1.0, 2)
    h -= np.clip(gul - 0.15, 0, 1) * 4.5 * sm(rim * 1.15, rim * 2.2, r) * (1 - sm(R0 * 0.72, R0 * 1.0, r))
    h += t.fbm(9, 3) * 0.5 * sm(R0, 60, r)
    t.h = (np.maximum(h, 0) + t.fbm(40, 3) * 1.4 * (1 - t.fade())) * (1 - t.fade(0.8, 1.0))
    lake = 10.5 - np.hypot(t.x + 1, t.y - 1) - t.fbm(12, 2) * 2
    t.pool(np.where(lake > -1, lake * 0.45, -9), np.full_like(t.h, t.h[t.r < 6].mean() + 0.8))
    t.mat = (1 - sm(0.55, 0.80, t.r / t.R)) * (0.62 + 0.38 * np.exp(-((r - rim) / 16.0) ** 2)) 
    t.fx = [["smoke", 0, 0, 30.0, 16], ["sparks", 0, 0, 32.0, 8]]


@sight("Hot spring", 150, {"lava": 1.6, "high": 0.7, "desert": 0.5, "grass": 0.35, "snow": 0.9}, seed=8, c1="e2cfae", c2="a8562e", kind=3, liquid="spring", rough=6, open=[0, 0, 40])
def spring(t):
    """a round blue eye with a rainbow round it and a sinter apron in low steps"""
    w = np.hypot(t.x * 0.88, t.y * 1.12) + t.fbm(24, 3) * 3.4
    pool = 14.5 - w
    lvl = 1.7
    steps = np.maximum(-pool, 0) / 5.0 + 0.45 * t.fbm(12, 2)
    st = np.floor(steps) + sm(0.72, 1.0, steps - np.floor(steps))
    h = lvl + 0.12 - np.minimum(0.32 * np.maximum(st, 0), 2.4)
    h = np.where(pool > 0, lvl - 0.25 - np.clip(pool, 0, 9) ** 1.2 * 0.5, h)
    t.h = mix(h, t.fbm(30, 3) * 0.6, sm(0.52, 0.86, t.r / t.R + t.fbm(18, 3) * 0.10)) * (1 - t.fade(0.82, 1.0))
    t.pool(np.where(pool > -0.5, pool * 0.72, -9), np.full_like(h, lvl))
    runs = np.zeros_like(h)
    for k in range(13):                                      # where it runs off, in rust and yellow: thin, forking, lost in the sinter
        a = k * 0.483 + t.rng.uniform(-0.2, 0.2)
        L = t.rng.uniform(12, 36)
        b, c_ = t.rng.uniform(-0.5, 0.5), t.rng.uniform(-0.35, 0.35)
        q = [(np.cos(a + b * u + c_ * np.sin(u * 5)) * (12 + L * u), np.sin(a + b * u + c_ * np.sin(u * 5)) * (12 + L * u)) for u in np.linspace(0, 1, 7)]
        ways = [(curve(q, 0.5), 1.0, 0.0)]
        m = q[3]
        a2 = a + b * 0.5 + t.rng.choice([-1, 1]) * 0.5
        ways.append((curve([m, (m[0] + np.cos(a2) * L * 0.25, m[1] + np.sin(a2) * L * 0.25), (m[0] + np.cos(a2 + 0.2) * L * 0.45, m[1] + np.sin(a2 + 0.2) * L * 0.45)], 0.5), 0.6, 0.4))
        for p, w0, s0 in ways:
            d, s, _, _ = t.line(p)
            wd = w0 * (2.3 * (1 - s) + 0.5) * (1 + 0.9 * t.fbm(4, 2))
            runs = np.maximum(runs, (1 - sm(wd * 0.3, wd + 0.6, d)) * (1 - 0.75 * np.clip(s + s0, 0, 1)))
    crust = 1 - sm(0.42, 0.74, t.r / t.R + t.fbm(16, 3) * 0.16)
    t.mat = np.clip(0.50 * crust + 0.5 * runs * crust, 0, 1)
    t.fx = [["steam", 0, 0, 0.5, 11]]


@sight("Butte", 300, {"canyon": 2.6, "desert": 1.3}, seed=11, kind=4, rough=34)
def butte(t):
    """a table of hard rock on its own skirt of rubble"""
    w = np.hypot(t.x * 0.86, t.y * 1.1) + t.fbm(70, 4) * 24 + t.fbm(18, 3) * 5
    E = 60.0
    d = E - w
    cap = 41.0 * sm(-2.6, 2.6, d) + 3.0 * sm(10, 15, d + 6 * t.fbm(26, 2))
    ledge = 24.0 * sm(-9.5, -5.0, d + t.fbm(30, 2) * 5)
    skirt = 15.0 * np.clip(1 - (w - E) / 54.0, 0, 1) ** 1.6
    h = np.maximum(np.maximum(cap, ledge), skirt)
    h -= np.clip(t.ridge(30, 3), 0, 1) * 3.0 * sm(E + 6, E + 16, w) * (1 - sm(E + 24, E + 52, w))
    h += t.fbm(22, 4) * 1.6 * sm(4, 12, np.abs(d))
    h = blocks(t, h, 40, lambda r: (lambda a, q: (np.cos(a) * q * 1.16, np.sin(a) * q * 0.9))(r.uniform(0, 6.28), r.uniform(70, 96)), 1.0, 3.0)
    t.h = h * (1 - t.fade(0.84, 1.0))


@sight("Needles", 320, {"canyon": 2.0, "desert": 0.9}, seed=67, kind=4, rough=34)
def needles(t):
    """three towers that were one table long ago"""
    h = np.zeros_like(t.x)
    for x0, y0, r0, tall in [(-52, 12, 20, 46), (8, -14, 15, 55), (50, 26, 24, 38), (20, 52, 9, 24)]:
        w = np.hypot((t.x - x0) * 0.95, (t.y - y0) * 1.1) + t.fbm(24, 3, 0.5, x0) * 7
        d = r0 - w
        c = tall * sm(-2.8, 2.6, d) + 2 * sm(4, 8, d)
        b = tall * 0.45 * sm(-8, -4, d + 3 * t.fbm(16, 2))
        s = tall * 0.36 * np.clip(1 - (w - r0) / (tall * 0.95), 0, 1) ** 1.5
        h = np.maximum(h, np.maximum(np.maximum(c, b), s))
    h += t.fbm(20, 4) * 1.2
    h = blocks(t, h, 40, lambda r: (r.uniform(-90, 90), r.uniform(-50, 70)), 0.9, 2.8)
    t.h = h * (1 - t.fade(0.82, 1.0))


@sight("Sinkhole", 180, {"jungle": 1.6, "grass": 1.0, "desert": 0.5, "forest": 0.6, "wetland": 0.5}, seed=14, kind=5, c1="a89a80", open=[0, 0, 44])
def sink(t):
    """the roof of a cave that fell in, with still water at the bottom and green round the rim"""
    w = np.hypot(t.x * 0.92, t.y * 1.05) + t.fbm(46, 4) * 9 + t.fbm(11, 3) * 2.2
    E = 41.0
    d = E - w
    floor_ = -23.0 + 5.0 * np.exp(-((t.x - 22) ** 2 + (t.y - 18) ** 2) / 150.0) + t.fbm(14, 3) * 1.4
    wall = sm(-2.6, 2.6, d)
    h = mix(t.fbm(40, 3) * 1.0 - 1.6 * np.exp(-np.maximum(-d, 0) / 9.0), floor_, wall)
    sh = (d > 0) & (t.y > -6)
    h = np.where(sh, np.maximum(h, -8 - 17 * sm(2.5, 7.5, d + t.fbm(9, 2) * 1.5)), h)
    t.h = h * (1 - t.fade(0.8, 1.0))
    lv = -21.6
    t.pool(np.where(d > 3, np.minimum((lv - h) * 1.1, (d - 4) * 0.6), -9), np.full_like(h, lv))
    h = t.h


@sight("Crater", 420, {"desert": 1.2, "salt": 1.0, "canyon": 0.4, "snow": 0.5, "dunes": 0.25}, seed=17, kind=6, rough=22, c1="9a8674", c2="7d6a5c")
def crater(t):
    """something fell here long ago"""
    w = t.r * (1 + 0.05 * t.fbm(110, 3)) + t.fbm(26, 3) * 3.0
    E = 104.0
    u = w / E
    bowl = -33.0 + 46.0 * np.clip((u - 0.22) / 0.78, 0, 1) ** 1.5
    h = np.where(u < 1, bowl, 13.0 * np.exp(-np.maximum(w - E, 0) / 20.0))
    h = gaussian_filter(h, 1.0)
    a = np.arctan2(t.y, t.x)
    gul = t.nz.ridge(a * 4.7, u * 0.7, 1.0, 3)
    h -= np.clip(gul - 0.2, 0, 1) * 5.0 * sm(0.36, 0.6, u) * (1 - sm(0.92, 1.0, u))
    h += 2.4 * np.exp(-((u - 0.62 + 0.03 * t.fbm(20, 2)) / 0.03) ** 2)
    h += 5.0 * np.exp(-(w / 13.0) ** 2) + t.ridge(40, 4) * 2.4 * np.exp(-((w - E * 1.02) / 20.0) ** 2) + t.fbm(18, 3) * 0.8
    h = blocks(t, h, 90, lambda r: (lambda a, q: (np.cos(a) * q, np.sin(a) * q))(r.uniform(0, 6.28), E * r.uniform(1.0, 1.5)), 1.2, 4.0, 0.6)
    t.h = h * (1 - t.fade(0.84, 1.0))
    t.mat = np.exp(-((w - E) / 24.0) ** 2) * 0.6


def make(name):
    e = S[name]
    big = e.get("big", False)
    t = Tile(e["size"], 1024 if big else 256, e.get("seed", 1))
    e["make"](t)
    d = t.done(32.0 if big else 64.0)
    path = OUT + ("big/" if big else "") + name + ".bin"
    Image.fromarray(d, "RGBA").save(path, "WEBP", lossless=True, exact=True, quality=100, method=6)
    out = {k: v for k, v in e.items() if k not in ("make", "seed", "big")}
    q = np.sqrt(0.5)
    f = lambda x, y: [round(float((x + y) * q / t.size), 4), round(float((x - y) * q / t.size), 4)]      # shares of its size, as x and z lie
    if "open" in e:
        x, y, r = e["open"]
        out["open"] = [*f(x, y), round(r / t.size, 4)]
    out["fx"] = [[k, *f(x, y), h, s] for k, x, y, h, s in t.fx]
    out["spots"] = [[i, *f(x, y), *r] for i, x, y, *r in t.spots]
    return name, out, os.path.getsize(path), float(t.h.min()), float(t.h.max())


if __name__ == "__main__":
    import wonders                                            # (the great ones: the same tool, sixteen times the picture)
    os.makedirs(OUT + "big", exist_ok=True)
    names = [a for a in sys.argv[1:] if a in S] or list(S)
    p = OUT + "sights.json"
    book = json.load(open(p))["sights"] if os.path.exists(p) else {}
    from multiprocessing import Pool
    with Pool(4) as pool:
        for n, e, b, lo, hi in pool.imap_unordered(make, names):
            book[n] = e
            print("%-10s %6.1f KB  %6.1f .. %5.1f m" % (n, b / 1024, lo, hi))
    old = json.load(open(p)).get("wonders", {}) if os.path.exists(p) else {}
    old.update(book)
    json.dump({"sights": {k: book[k] for k in S if k in book and not S[k].get("big")}, "wonders": {k: old[k] for k in S if k in old and S[k].get("big")}}, open(p, "w"), indent=1)
