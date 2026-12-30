"""V3 world round 9b: desert nature kit for the Halden region (Sennet Wash). Landmark rocks the eye can steer by and
the small life of a dry valley: a hoodoo spire, a little natural arch, tilted slabs, a boulder cluster, a balanced
rock, a dead tree, a spike tree, a whip shrub, barrel cacti, saltbush, a grazer's bones, a trail cairn.

Same passes, camera and atlas as the town kit (town.py); sandstone uses the cave's banded strata material.
Sizes are real (a hoodoo 6 m, a barrel cactus 0.5 m). Fronts face south (the camera).

    blender -b --python nature.py -- <cells dir> nat_hoodoo,... --cells  (nat_: the Gemini set has rock_arch / hoodoo / cairn)      (Grigor's PC)
    python3 blender/pixel_town/nature.py <copy of pixel/town> --pack-cells <staged cells>   (cloud: pack)
"""
import math
import os
import random
import sys

import bpy
import numpy as np  # noqa: F401

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import town as T  # noqa: E402
import cave as CV  # noqa: E402  (strata material)

C = T.C
SANDST = (0.66, 0.50, 0.36)
GREYROCK = (0.56, 0.50, 0.44)
BARK = (0.42, 0.36, 0.30)
DEADWOOD = (0.66, 0.60, 0.52)
SAGE = (0.52, 0.56, 0.44)
CACTUS = (0.36, 0.48, 0.32)
BONE = (0.86, 0.82, 0.72)


def _lump(b, c, s, seed, m, sub=3, rough=0.18, squash=(1.0, 1.0, 1.0), rot=0.0):
    """a rounded rock: an ico sphere pushed about by a few sine waves (no modifiers: same on the PC and in the cloud)"""
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=sub, radius=1.0, location=c)
    ob = bpy.context.object
    rng = random.Random(seed)
    w = [(rng.uniform(1.5, 3.5), rng.uniform(0, 6.3), rng.uniform(1.5, 3.5), rng.uniform(0, 6.3)) for _ in range(3)]
    for v in ob.data.vertices:
        p = v.co
        n = sum(math.sin(p.x * a + b2) * math.sin(p.y * c2 + d) for (a, b2, c2, d) in w) / 3.0
        n += math.sin(p.z * 5.0 + seed) * 0.3
        v.co = p * (1.0 + rough * n)
        if v.co.z < -0.55:                         # a flat foot: it sits on the ground
            v.co.z = -0.55 + (v.co.z + 0.55) * 0.2
    ob.scale = (s * squash[0], s * squash[1], s * squash[2])
    ob.rotation_euler = (0, 0, rot)
    ob.location = (c[0], c[1], c[2] + 0.55 * s * squash[2])
    ob.data.materials.append(m)
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(38))
    C.attach(ob, b.root)
    return ob


def _strata(b):
    return CV.strata_mat(b)


def k_hoodoo(b):
    """A hoodoo: a 6 m spire of soft banded sandstone under a hard dark cap rock, a talus apron round its foot."""
    st = _strata(b)
    z = 0.0
    for i, (r, h) in enumerate(((1.6, 1.4), (1.25, 1.2), (0.95, 0.9), (1.05, 0.8), (0.8, 0.9), (0.62, 0.8))):
        _lump(b, (0.05 * math.sin(i * 1.7), 0.05 * math.cos(i), z), r, 40 + i, st, squash=(1.0, 0.95, h / (r * 1.1)),
              rough=0.12)
        z += h * 0.92
    _lump(b, (0.08, 0.0, z - 0.1), 0.95, 50, b.m("caprock", (0.40, 0.33, 0.28)), squash=(1.1, 1.0, 0.38), rough=0.1)
    rng = random.Random(51)
    for k in range(12):
        a = rng.uniform(0, 6.28)
        d = rng.uniform(1.6, 2.6)
        _lump(b, (math.cos(a) * d, math.sin(a) * d, 0), rng.uniform(0.12, 0.35), 60 + k, b.m("talus", SANDST), sub=2,
              squash=(1, 1, 0.7))
    return z + 0.4, 1.8


def k_arch(b):
    """A small natural arch, 6 m across and 4 m high, eroded out of a sandstone fin, running east-west."""
    st = _strata(b)
    for x in (-2.4, 2.4):
        _lump(b, (x, 0, 0), 1.3, 70 + int(x), st, squash=(0.9, 0.7, 1.6), rough=0.14)
    for k in range(9):
        t = k / 8.0
        x = -2.2 + 4.4 * t
        zz = 2.9 + math.sin(t * math.pi) * 0.9
        _lump(b, (x, 0, zz - 0.5), 0.75, 80 + k, st, squash=(1.0, 0.75, 0.75), rough=0.12)
    rng = random.Random(81)
    for k in range(8):
        _lump(b, (rng.uniform(-3.2, 3.2), rng.uniform(-1.4, 1.4), 0), rng.uniform(0.15, 0.4), 90 + k, b.m("talus", SANDST),
              sub=2, squash=(1, 1, 0.7))
    return 4.6, 3.2


def k_slabs(b):
    """Tilted sandstone slabs pushed up out of the ground, a ridge of them in a row."""
    st = _strata(b)
    rng = random.Random(7)
    for k in range(5):
        x = -2.4 + k * 1.2 + rng.uniform(-0.2, 0.2)
        h = rng.uniform(1.0, 2.2)
        ob = b.box((x, rng.uniform(-0.3, 0.3), h * 0.45), (1.0, 0.45, h), st, rot=rng.uniform(-0.2, 0.2))
        ob.rotation_euler = (math.radians(rng.uniform(18, 32)), 0, rng.uniform(-0.25, 0.25))
    for k in range(10):
        _lump(b, (rng.uniform(-3, 3), rng.uniform(-1.2, 0.2), 0), rng.uniform(0.1, 0.3), 120 + k, b.m("talus", SANDST),
              sub=2, squash=(1, 1, 0.6))
    return 2.2, 1.8


def k_boulders(b):
    """Three rounded granite boulders leaning together, room to crouch behind them."""
    m = b.m("granite", GREYROCK)
    _lump(b, (-0.9, 0.2, 0), 1.2, 130, m, squash=(1.1, 1.0, 0.85))
    _lump(b, (0.9, 0.0, 0), 0.95, 131, m, squash=(1.0, 1.1, 0.9))
    _lump(b, (0.1, 0.9, 0), 0.8, 132, m, squash=(1.0, 1.0, 0.8))
    rng = random.Random(133)
    for k in range(6):
        _lump(b, (rng.uniform(-2, 2), rng.uniform(-1.4, 1.2), 0), rng.uniform(0.1, 0.25), 140 + k, m, sub=2,
              squash=(1, 1, 0.7))
    return 2.3, 2.0


def k_balanced(b):
    """A balanced rock: a big rounded block on a narrow pedestal, the kind people climb to see far."""
    st = _strata(b)
    _lump(b, (0, 0, 0), 0.9, 150, st, squash=(1.0, 1.0, 1.1), rough=0.12)
    _lump(b, (0.0, 0.0, 1.45), 0.55, 151, st, squash=(0.8, 0.8, 1.0), rough=0.1)
    _lump(b, (0.2, 0.0, 2.25), 1.4, 152, b.m("caprock", (0.48, 0.38, 0.30)), squash=(1.1, 0.95, 0.75), rough=0.12)
    return 4.3, 1.6


def _branch(b, a, d, length, r, m, depth, rng):
    """a crooked branch from a along d (radians: yaw, pitch), forking"""
    yaw, pitch = d
    end = (a[0] + math.cos(yaw) * math.cos(pitch) * length, a[1] + math.sin(yaw) * math.cos(pitch) * length,
           a[2] + math.sin(pitch) * length)
    b.line(a, end, r, m, segs=6)
    if depth <= 0:
        return [end]
    tips = []
    for k in range(2 if depth > 1 else rng.choice((1, 2))):
        tips += _branch(b, end, (yaw + rng.uniform(-0.9, 0.9), pitch + rng.uniform(-0.35, 0.15)), length * rng.uniform(0.6, 0.8),
                        r * 0.7, m, depth - 1, rng)
    return tips


def k_deadtree(b):
    """A dead tree, bleached and twisted, bark peeling, a few branches broken short; birds sit in these."""
    rng = random.Random(161)
    m = b.m("deadwood", DEADWOOD)
    b.line((0, 0, 0), (0.15, 0.05, 1.6), 0.18, m, segs=8)
    b.line((0.15, 0.05, 1.6), (-0.1, 0.2, 2.6), 0.13, m, segs=8)
    _branch(b, (0.15, 0.05, 1.6), (0.3, 0.6), 1.2, 0.08, m, 2, rng)
    _branch(b, (-0.1, 0.2, 2.6), (2.6, 0.5), 1.0, 0.06, m, 2, rng)
    _branch(b, (-0.05, 0.15, 2.3), (4.4, 0.7), 0.9, 0.05, m, 1, rng)
    for k in range(4):
        a = rng.uniform(0, 6.28)
        b.line((0, 0, 0.1), (math.cos(a) * 0.7, math.sin(a) * 0.7, 0.02), 0.07, m, segs=6)
    return 3.8, 1.4


def k_spiketree(b):
    """A spike tree (an original desert succulent tree): a shaggy trunk forking into arms, each ending in a ball of
    stiff blue-green spikes."""
    rng = random.Random(171)
    trunk = b.m("shag", (0.46, 0.40, 0.32))
    spike = b.m("spikes", (0.40, 0.54, 0.46))
    b.line((0, 0, 0), (0.1, 0, 1.8), 0.2, trunk, segs=8)
    tips = _branch(b, (0.1, 0, 1.8), (0.4, 0.9), 0.9, 0.13, trunk, 1, rng)
    tips += _branch(b, (0.1, 0, 1.8), (3.4, 0.8), 0.8, 0.12, trunk, 1, rng)
    for t in tips:
        for k in range(14):
            a = rng.uniform(0, 6.28)
            e = rng.uniform(-0.4, 1.2)
            ln = rng.uniform(0.3, 0.5)
            b.line(t, (t[0] + math.cos(a) * math.cos(e) * ln, t[1] + math.sin(a) * math.cos(e) * ln, t[2] + math.sin(e) * ln),
                   0.025, spike, segs=4)
    return 3.6, 1.4


def k_whips(b):
    """A whip shrub: a fountain of long thin thorny stems from one root, red flower tips (in the dry season grey)."""
    rng = random.Random(181)
    stem = b.m("whipstem", (0.46, 0.44, 0.34))
    tip = b.m("whiptip", (0.80, 0.30, 0.20))
    for k in range(16):
        a = rng.uniform(0, 6.28)
        lean = rng.uniform(0.05, 0.35)
        ln = rng.uniform(2.0, 3.2)
        e = (math.cos(a) * lean * ln, math.sin(a) * lean * ln, ln)
        b.line((0, 0, 0), e, 0.03, stem, segs=4)
        b.line(e, (e[0] * 1.06, e[1] * 1.06, e[2] + 0.22), 0.04, tip, segs=4)
    return 3.4, 1.0


def k_barrelcacti(b):
    """A clump of barrel cacti, ribbed, a crown of yellow flowers on the biggest."""
    m = b.m("cactus", CACTUS)
    for (x, y, r, h) in ((0, 0, 0.32, 0.6), (0.55, 0.2, 0.22, 0.4), (-0.45, 0.3, 0.2, 0.35), (0.2, -0.45, 0.16, 0.28)):
        ob = b.cyl((x, y, h / 2), r, h, m, segs=14)
        b.dome((x, y, h), r, r * 0.6, m, segs=14)
        for k in range(10):
            a = k * 0.628
            b.box((x + math.cos(a) * r, y + math.sin(a) * r, h / 2), (0.025, 0.025, h * 0.9), b.m("rib", (0.30, 0.40, 0.26)), rot=a)
    for k in range(6):
        a = k * 1.05
        b.cyl((math.cos(a) * 0.12, math.sin(a) * 0.12, 0.8), 0.05, 0.04, b.m("cflower", (0.92, 0.78, 0.30)), segs=8)
    return 0.9, 0.8


def k_saltbush(b):
    """Saltbush: a low rounded grey-green shrub of tiny leaves, three of them together."""
    m = b.m("saltbush", SAGE)
    m2 = b.m("saltbush2", (0.60, 0.62, 0.52))
    _lump(b, (0, 0, 0), 0.55, 191, m, sub=3, rough=0.25, squash=(1.2, 1.0, 0.8))
    _lump(b, (0.8, 0.3, 0), 0.4, 192, m2, sub=3, rough=0.25, squash=(1.1, 1.0, 0.8))
    _lump(b, (-0.6, 0.45, 0), 0.35, 193, m, sub=3, rough=0.25, squash=(1.0, 1.0, 0.8))
    return 0.9, 1.0


def k_bones(b):
    """A grazer's bones bleached on the sand: skull with curved horns, a ribcage arch, scattered leg bones."""
    m = b.m("bone", BONE)
    _lump(b, (-1.1, 0.1, 0), 0.22, 201, m, sub=2, rough=0.08, squash=(1.4, 0.8, 0.7))
    for s in (-1, 1):
        b.line((-1.0, 0.1 + s * 0.12, 0.25), (-0.8, 0.1 + s * 0.45, 0.55), 0.035, m, segs=6)
        b.line((-0.8, 0.1 + s * 0.45, 0.55), (-0.95, 0.1 + s * 0.6, 0.75), 0.025, m, segs=6)
    b.line((-0.8, 0, 0.08), (1.0, 0, 0.12), 0.04, m, segs=6)
    for k in range(7):
        x = -0.5 + k * 0.22
        for s in (-1, 1):
            b.line((x, 0, 0.12), (x + 0.05, s * 0.35, 0.35 - k * 0.02), 0.022, m, segs=4)
            b.line((x + 0.05, s * 0.35, 0.35 - k * 0.02), (x + 0.1, s * 0.45, 0.02), 0.02, m, segs=4)
    rng = random.Random(202)
    for k in range(4):
        x, y = rng.uniform(-0.5, 1.6), rng.uniform(-0.9, 0.9)
        a = rng.uniform(0, 3.14)
        b.line((x, y, 0.03), (x + math.cos(a) * 0.5, y + math.sin(a) * 0.5, 0.03), 0.03, m, segs=6)
    return 0.8, 1.4


def k_cairn(b):
    """A trail cairn: flat stones stacked chest high, a strip of faded red cloth tied round the top (people mark the
    way to something with these)."""
    m = b.m("cairnstone", (0.56, 0.48, 0.40))
    rng = random.Random(211)
    z = 0.0
    for k in range(7):
        s = 0.42 - k * 0.04
        _lump(b, (rng.uniform(-0.05, 0.05), rng.uniform(-0.05, 0.05), z), s, 220 + k, m, sub=2, rough=0.1,
              squash=(1.0, 0.9, 0.42))
        z += s * 0.42 * 1.1 + 0.02
    b.box((0.0, -0.2, z - 0.05), (0.12, 0.02, 0.35), b.m("ragcloth", (0.62, 0.24, 0.18)))
    return z + 0.2, 0.6


NATURE = {
    "nat_hoodoo": (k_hoodoo, ["landmark", "cover", "climb"], 5.2, 5.2),
    "nat_arch": (k_arch, ["landmark", "cover"], 7.6, 3.0),
    "nat_slabs": (k_slabs, ["cover"], 6.4, 2.6),
    "nat_boulders": (k_boulders, ["cover"], 4.4, 3.6),
    "nat_balanced": (k_balanced, ["landmark", "climb"], 3.2, 3.0),
    "nat_dead": (k_deadtree, ["tree", "birds"], 3.0, 3.0),
    "nat_spike": (k_spiketree, ["tree"], 3.0, 3.0),
    "nat_whips": (k_whips, ["plant"], 2.8, 2.8),
    "nat_barrelcacti": (k_barrelcacti, ["plant", "cactus", "water"], 1.6, 1.4),
    "nat_saltbush": (k_saltbush, ["plant", "brush"], 2.2, 1.6),
    "nat_bones": (k_bones, ["trail", "story"], 3.2, 2.0),
    "nat_cairn": (k_cairn, ["trail", "landmark"], 1.0, 1.0),
}
T.KINDS.update(NATURE)


if __name__ == "__main__":
    T.main()
