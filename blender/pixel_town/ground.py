"""V3 world round 11k: ground dressing, flat or low pieces that break up open sand. A cracked mud pan, a salt crust
patch, a pebble scatter, an old fire ring of stones with ash, bleached driftwood, wind-blown rubbish caught on a
stone, a cluster of dry seed pods, a scatter of flat paving stones from an old path.

Same passes, camera and atlas as the town kit (town.py). Real sizes. Built in game axes: x east, y north.

    blender -b --python ground.py -- <cells dir> gnd_mud,... --cells      (Grigor's PC)
    python3 blender/pixel_town/ground.py <copy of pixel/town> --pack-cells <staged cells>   (cloud: pack)
"""
import math
import os
import random
import sys

import bpy  # noqa: F401
import numpy as np  # noqa: F401

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import town as T  # noqa: E402
import nature as N  # noqa: E402

C = T.C


def _plate(b, c, r, m, n=7, rng=None, h=0.03, rot=0.0):
    """an irregular flat polygon (a mud plate, a paving stone)"""
    rng = rng or random.Random(1)
    verts = []
    for k in range(n):
        a = rot + k * 2 * math.pi / n + rng.uniform(-0.2, 0.2)
        rr = r * rng.uniform(0.75, 1.0)
        verts.append((c[0] + math.cos(a) * rr, c[1] + math.sin(a) * rr))
    me = bpy.data.meshes.new("plate")
    vs = [(x, y, c[2]) for x, y in verts] + [(x, y, c[2] + h) for x, y in verts]
    faces = [list(range(n))[::-1], list(range(n, 2 * n))]
    for k in range(n):
        j = (k + 1) % n
        faces.append([k, j, n + j, n + k])
    me.from_pydata(vs, [], faces)
    ob = bpy.data.objects.new("plate", me)
    bpy.context.collection.objects.link(ob)
    ob.data.materials.append(m)
    C.attach(ob, b.root)
    return ob


def k_mud(b):
    """A dried mud pan 4 m across: curled polygon plates with dark cracks between them, a ragged edge where the
    plates thin out into the sand (no round rim)."""
    rng = random.Random(8001)
    _plate(b, (0.0, 0.0, 0.0), 1.75, b.m("crack", (0.46, 0.36, 0.28)), n=13, rng=rng, h=0.012, rot=0.3)
    for i in range(-5, 6):
        for j in range(-5, 6):
            x, y = i * 0.42 + rng.uniform(-0.12, 0.12), j * 0.42 + rng.uniform(-0.12, 0.12)
            d = math.sqrt(x * x + y * y)
            if d > 2.1 or (d > 1.5 and rng.random() < (d - 1.5) / 0.6):
                continue
            tone = rng.uniform(-0.03, 0.03)
            col = (0.70 + tone, 0.56 + tone, 0.42 + tone) if (i + j) % 2 else (0.66 + tone, 0.52 + tone, 0.40 + tone)
            _plate(b, (x, y, 0.01), 0.22, b.m("mud%d" % ((i + j) % 2), col), n=6, rng=rng, h=0.03, rot=rng.uniform(0, 1))
    return 0.05, 2.1


def k_salt(b):
    """A salt crust patch: thin white crust plates, densest in the middle, breaking up into flakes at a ragged edge
    so it fades into the sand (no disc), with a few raised ridges."""
    rng = random.Random(8011)
    for k in range(150):
        a = rng.uniform(0, 6.28)
        r = 2.0 * math.sqrt(rng.random())
        if r > 1.2 and rng.random() < (r - 1.2) / 0.8:
            continue
        x, y = math.cos(a) * r * 1.15, math.sin(a) * r * 0.85
        w = 0.93 - 0.10 * (r / 2.0) + rng.uniform(-0.03, 0.02)
        _plate(b, (x, y, 0.0), rng.uniform(0.12, 0.34) * (1.0 - 0.4 * r / 2.0), b.m("salt%d" % (k % 3), (w, w - 0.02, w - 0.07)),
               n=rng.choice([5, 6, 7]), rng=rng, h=0.012, rot=rng.uniform(0, 6))
    for k in range(9):
        a = rng.uniform(0, 6.28)
        r = rng.uniform(0.1, 1.0)
        b.box((math.cos(a) * r, math.sin(a) * r, 0.02), (rng.uniform(0.3, 0.7), 0.035, 0.03), b.m("ridge", (0.97, 0.96, 0.92)), rot=rng.uniform(0, 3.14))
    return 0.04, 2.1


def k_pebbles(b):
    """A scatter of rounded pebbles and a few fist stones, mixed colours."""
    rng = random.Random(8021)
    for k in range(40):
        x, y = rng.gauss(0, 0.7), rng.gauss(0, 0.6)
        r = rng.uniform(0.03, 0.09) if k > 5 else rng.uniform(0.1, 0.16)
        col = rng.choice([(0.56, 0.48, 0.40), (0.62, 0.58, 0.52), (0.44, 0.36, 0.30), (0.70, 0.62, 0.50)])
        b.dome((x, y, 0.0), r, r * 0.7, b.m("peb%d" % (k % 4), col), segs=8)
    return 0.15, 1.5


def k_firering(b):
    """An old fire ring: a circle of blackened stones round ash and charred sticks."""
    b.cyl((0, 0, 0.01), 0.5, 0.02, b.m("ash", (0.40, 0.38, 0.36)), segs=16)
    rng = random.Random(8031)
    for k in range(10):
        a = k * 0.628
        N._lump(b, (math.cos(a) * 0.62, math.sin(a) * 0.62, 0.05), 0.14, 8032 + k, b.m("stone", (0.42, 0.38, 0.34)), sub=1, rough=0.2)
    for k in range(4):
        a = rng.uniform(0, 6.28)
        b.line((math.cos(a) * 0.3, math.sin(a) * 0.3, 0.04), (-math.cos(a) * 0.2, -math.sin(a) * 0.2, 0.06), 0.03, b.m("char", (0.12, 0.10, 0.09)))
    return 0.25, 0.8


def k_driftwood(b):
    """Bleached driftwood: a twisted trunk with a root fan and two broken branches, silver grey."""
    m = b.m("wood", (0.78, 0.74, 0.66))
    pts = [(-1.6, 0.1, 0.18), (-0.6, -0.05, 0.2), (0.4, 0.1, 0.17), (1.3, 0.0, 0.12)]
    for k in range(3):
        b.line(pts[k], pts[k + 1], 0.17 - k * 0.03, m, segs=8)
    for k in range(6):
        a = math.pi / 2 + (k - 2.5) * 0.45
        b.line((-1.6, 0.1, 0.2), (-1.6 - 0.2 * abs(math.cos(a)), 0.1 + math.sin(a) * 0.7, 0.2 + math.cos(a) * 0.5 + 0.2), 0.04, m, segs=5)
    b.line((0.2, 0.05, 0.25), (0.6, 0.7, 0.5), 0.05, m, segs=5)
    b.line((0.9, 0.0, 0.2), (1.2, -0.6, 0.35), 0.04, m, segs=5)
    return 0.8, 1.8


def k_rubbish(b):
    """Wind-blown rubbish caught against a stone: a torn sheet of plastic, a crushed can, a strip of cloth."""
    N._lump(b, (0, 0.2, 0.15), 0.3, 8051, b.m("stone", (0.58, 0.50, 0.42)), sub=1, rough=0.25)
    sh = b.box((-0.1, -0.05, 0.12), (0.6, 0.02, 0.3), b.m("sheet", (0.72, 0.80, 0.82)))
    sh.rotation_euler = (math.radians(-35), 0, 0.3)
    b.cyl((0.5, -0.3, 0.03), 0.04, 0.06, b.m("can", (0.70, 0.22, 0.20)), segs=8, axis="X")
    b.box((-0.5, -0.3, 0.01), (0.5, 0.08, 0.01), b.m("cloth", (0.30, 0.42, 0.56)), rot=0.6)
    return 0.4, 0.8


def k_pods(b):
    """A drift of dry seed pods and husks blown into a hollow, with a few twigs."""
    rng = random.Random(8061)
    for k in range(26):
        x, y = rng.gauss(0, 0.5), rng.gauss(0, 0.35)
        ob = b.box((x, y, 0.03), (0.12, 0.04, 0.04), b.m("pod%d" % (k % 3), [(0.62, 0.48, 0.30), (0.52, 0.38, 0.24), (0.70, 0.60, 0.42)][k % 3]), rot=rng.uniform(0, 3.14))
    for k in range(5):
        a = rng.uniform(0, 6.28)
        b.line((rng.uniform(-0.5, 0.5), rng.uniform(-0.3, 0.3), 0.02), (math.cos(a) * 0.6, math.sin(a) * 0.4, 0.03), 0.012, b.m("twig", (0.40, 0.32, 0.24)))
    return 0.08, 1.0


def k_paving(b):
    """Flat paving stones from an old first-wave path, half buried, a few missing."""
    rng = random.Random(8071)
    for k in range(9):
        if k in (3, 7):
            continue
        x = -2.0 + k * 0.5 + rng.uniform(-0.05, 0.05)
        _plate(b, (x, rng.uniform(-0.08, 0.08), 0.0), 0.28, b.m("pave", (0.68, 0.64, 0.58)), n=5, rng=rng, h=0.04, rot=rng.uniform(0, 1))
    return 0.05, 2.2


GROUND = {
    "gnd_mud": (k_mud, ["ground"], 4.2, 4.2),
    "gnd_salt": (k_salt, ["ground", "loot"], 4.0, 4.0),
    "gnd_pebbles": (k_pebbles, ["ground"], 3.0, 2.6),
    "gnd_firering": (k_firering, ["camp", "clue"], 1.6, 1.6),
    "gnd_driftwood": (k_driftwood, ["fuel", "ground"], 3.6, 1.6),
    "gnd_rubbish": (k_rubbish, ["salvage", "ground"], 1.6, 1.0),
    "gnd_pods": (k_pods, ["food", "ground"], 2.0, 1.4),
    "gnd_paving": (k_paving, ["ruin", "ground"], 4.6, 0.8),
}
T.KINDS.update(GROUND)


if __name__ == "__main__":
    T.main()
