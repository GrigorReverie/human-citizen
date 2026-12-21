"""V3 world round 13c: what travellers leave along the valley path. A waymark cairn with a faded rag flag, a wayside
shrine (a stone niche with offerings and candle stubs), a water cache (a buried drum under a marker pole), a
handcart tipped over with a broken wheel, a stone seat with a shade cloth on sticks, a carved distance post, a
signal mirror on a post, an old tent ring of stones.

Same passes, camera and atlas as the town kit (town.py). Real sizes. Built in game axes: x east, y north. Faces that
matter look south / west (towards the camera).

    blender -b --python trailkit.py -- <cells dir> trl_cairn,... --cells      (Grigor's PC)
    python3 blender/pixel_town/trailkit.py <copy of pixel/town> --pack-cells <staged cells>   (cloud: pack)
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
STONE = (0.62, 0.54, 0.46)
STONE2 = (0.54, 0.46, 0.40)
WOOD = (0.56, 0.44, 0.32)
OLDWOOD = (0.62, 0.56, 0.48)
RAG = (0.70, 0.30, 0.24)
CLOTH = (0.74, 0.66, 0.50)
METAL = (0.50, 0.50, 0.48)
BLUE = (0.30, 0.42, 0.52)
WAX = (0.90, 0.86, 0.74)


def _stones(b, pts, s, seed, m):
    for k, (x, y, z) in enumerate(pts):
        N._lump(b, (x, y, z), s, seed + k, m, sub=2, squash=(1.0, 1.0, 0.7))


def k_cairn(b):
    """A waymark cairn 1.4 m tall of stacked flat stones, a stick wedged in its top with a faded red rag."""
    rng = random.Random(1301)
    z = 0.0
    for k, s in enumerate((0.42, 0.36, 0.3, 0.25, 0.2, 0.15)):
        N._lump(b, (rng.uniform(-0.05, 0.05), rng.uniform(-0.05, 0.05), z), s, 1302 + k, b.m("st%d" % (k % 2), STONE if k % 2 else STONE2),
                sub=2, squash=(1.1, 1.0, 0.55))
        z += s * 0.62
    b.line((0.0, 0.0, z - 0.1), (0.05, 0.0, z + 0.7), 0.02, b.m("stick", WOOD), segs=4)
    rag = b.box((0.18, 0.0, z + 0.55), (0.3, 0.02, 0.16), b.m("rag", RAG))
    rag.rotation_euler = (0, math.radians(-12), math.radians(-20))
    _stones(b, [(0.6, -0.3, 0), (-0.5, -0.4, 0)], 0.1, 1310, b.m("st0", STONE2))
    return z + 0.75, 0.6


def k_shrine(b):
    """A wayside shrine: a niche of stacked stone 1.3 m tall with a slab roof, open to the south, a small carved
    figure inside, candle stubs, a few coins, a cup, beads hung from the roof."""
    st = b.m("st", STONE)
    b.box((-0.42, 0.0, 0.55), (0.24, 0.6, 1.1), st)
    b.box((0.42, 0.0, 0.55), (0.24, 0.6, 1.1), st)
    b.box((0.0, 0.22, 0.55), (0.6, 0.16, 1.1), st)
    b.box((0.0, 0.0, 0.08), (0.9, 0.7, 0.16), b.m("st2", STONE2))
    roof = b.box((0.0, 0.0, 1.17), (1.15, 0.85, 0.12), b.m("st2", STONE2))
    roof.rotation_euler = (math.radians(-5), 0, 0)
    fig = b.m("fig", (0.70, 0.60, 0.44))
    b.cyl((0.0, 0.1, 0.32), 0.07, 0.3, fig, segs=10)
    b.dome((0.0, 0.1, 0.47), 0.06, 0.07, fig, segs=10)
    wx = b.m("wax", WAX)
    for x in (-0.22, 0.18, 0.26):
        b.cyl((x, -0.15, 0.2), 0.03, 0.08 + 0.04 * (x > 0), wx, segs=8)
    b.cyl((-0.12, -0.2, 0.2), 0.04, 0.07, b.m("cup", BLUE), segs=10)
    for k in range(4):
        b.cyl((0.05 + k * 0.05, -0.22, 0.165), 0.018, 0.006, b.m("coin", (0.80, 0.66, 0.30)), segs=8)
    for x in (-0.2, 0.2):
        for k in range(5):
            b.dome((x, -0.32, 1.05 - k * 0.07), 0.02, 0.02, b.m("bead", (0.60, 0.24, 0.30) if k % 2 else (0.86, 0.80, 0.60)), segs=6)
    return 1.3, 0.7


def k_cache(b):
    """A water cache: a drum buried to its lid under a low stone ring, a tall marker pole with a strip of reflective
    tape, a tin cup on a wire."""
    b.cyl((0, 0, 0.04), 0.32, 0.08, b.m("drum", BLUE), segs=16)
    b.cyl((0, 0, 0.085), 0.28, 0.01, b.m("lid", METAL), segs=16)
    b.box((0.05, 0, 0.1), (0.12, 0.04, 0.02), b.m("handle", (0.30, 0.30, 0.30)))
    pts = [(math.cos(a) * 0.55, math.sin(a) * 0.55, 0) for a in [k * 2 * math.pi / 9 for k in range(9)]]
    _stones(b, pts, 0.12, 1320, b.m("st", STONE))
    b.line((0.5, 0.45, 0.0), (0.5, 0.45, 2.2), 0.03, b.m("pole", WOOD), segs=5)
    b.box((0.5, 0.42, 2.0), (0.07, 0.02, 0.25), b.m("tape", (0.92, 0.80, 0.30)))
    b.line((0.5, 0.42, 1.0), (0.5, 0.32, 0.8), 0.006, b.m("wire", METAL), segs=3)
    b.cyl((0.5, 0.3, 0.74), 0.045, 0.08, b.m("cup", METAL), segs=10)
    return 2.2, 0.8


def k_cart(b):
    """A two-wheeled handcart slumped where its south wheel broke: the bed tilted down onto that side, the good
    wheel still on, spokes of the broken one in the sand, its load of sacks spilled."""
    w = b.m("wood", OLDWOOD)
    tilt = (math.radians(-13), 0, 0)
    bed = b.box((0.0, 0.0, 0.5), (1.6, 1.0, 0.07), w)
    bed.rotation_euler = tilt
    for y in (-0.5, 0.5):
        r = b.box((0.0, y, 0.62 + y * 0.22), (1.6, 0.05, 0.22), w)
        r.rotation_euler = tilt
    for y in (-0.38, 0.38):
        b.line((0.8, y, 0.52 + y * 0.22), (1.8, y, 0.06), 0.03, w, segs=5)
    whl = b.m("wheel", (0.36, 0.30, 0.24))
    b.cyl((0.0, 0.62, 0.45), 0.45, 0.06, whl, segs=18, axis="Y")
    b.cyl((0.0, 0.66, 0.45), 0.08, 0.1, b.m("hub", (0.30, 0.30, 0.30)), segs=10, axis="Y")
    for k in range(3):
        a = k * 0.9 + 0.3
        b.line((0.1, -0.85, 0.02), (0.1 + math.cos(a) * 0.42, -0.85 + math.sin(a) * 0.3, 0.03), 0.02, whl, segs=4)
    rim = b.cyl((-0.3, -0.95, 0.02), 0.3, 0.04, whl, segs=14)
    sk = b.m("sack", CLOTH)
    for x, y in ((-0.5, -0.8), (-0.05, -1.05), (0.45, -0.75)):
        o = b.dome((x, y, 0), 0.25, 0.2, sk, segs=10)
        o.scale = (0.3, 0.2, 0.2)
    return 0.9, 1.4


def k_seat(b):
    """A stone seat by the path: a slab on two blocks, a shade cloth stretched on three sticks above it, a pot
    left on the slab."""
    st = b.m("st", STONE)
    for x in (-0.55, 0.55):
        b.box((x, 0, 0.2), (0.3, 0.4, 0.4), st)
    b.box((0, 0, 0.45), (1.5, 0.5, 0.1), b.m("st2", STONE2))
    sticks = [(-0.9, -0.4), (0.9, -0.4), (0.0, 0.6)]
    for x, y in sticks:
        b.line((x, y, 0.0), (x * 0.9, y * 0.9, 1.8), 0.025, b.m("stick", WOOD), segs=4)
    bpy.ops.mesh.primitive_plane_add(size=1.0)
    ob = bpy.context.object
    me = ob.data
    vs = [(x * 0.9, y * 0.9, 1.78) for x, y in sticks]
    import bmesh
    bm = bmesh.new()
    vv = [bm.verts.new(v) for v in vs]
    bm.faces.new(vv)
    bm.to_mesh(me)
    bm.free()
    ob.data.materials.append(b.m("cloth", CLOTH))
    C.attach(ob, b.root)
    b.cyl((0.4, 0.0, 0.58), 0.1, 0.16, b.m("pot", (0.56, 0.36, 0.26)), segs=10)
    return 1.85, 1.0


def k_distpost(b):
    """A carved distance post: a squared timber 1.5 m tall, its top cut to a point, notches and a carved arrow
    with numbers worn by sand."""
    w = b.m("post", OLDWOOD)
    b.box((0, 0, 0.7), (0.18, 0.18, 1.4), w)
    bpy.ops.mesh.primitive_cone_add(vertices=4, radius1=0.13, radius2=0.0, depth=0.18, location=(0, 0, 1.49))
    ob = bpy.context.object
    ob.rotation_euler = (0, 0, math.pi / 4)
    ob.data.materials.append(w)
    C.attach(ob, b.root)
    cut = b.m("cut", (0.32, 0.26, 0.20))
    for k in range(4):
        b.box((0, -0.092, 0.5 + k * 0.12), (0.12, 0.01, 0.025), cut)
    b.box((0, -0.092, 1.15), (0.1, 0.01, 0.025), cut)
    b.box((0.04, -0.092, 1.18), (0.04, 0.01, 0.04), cut, rot=0.0)
    b.box((-0.092, 0, 1.0), (0.01, 0.12, 0.025), cut)
    _stones(b, [(0.15, -0.15, 0), (-0.15, 0.12, 0), (0.1, 0.18, 0)], 0.09, 1340, b.m("st", STONE))
    return 1.6, 0.4


def k_mirror(b):
    """A signal mirror on a post: a square of polished metal on a swivel, a sighting ring, guyed with wire."""
    p = b.m("pole", WOOD)
    b.line((0, 0, 0), (0, 0, 2.0), 0.035, p, segs=5)
    mr = b.box((0.0, -0.05, 2.15), (0.4, 0.02, 0.4), b.m("mirror", (0.88, 0.90, 0.92)))
    mr.rotation_euler = (math.radians(-35), 0, math.radians(-30))
    b.box((0.0, -0.035, 2.15), (0.44, 0.015, 0.44), b.m("frame", (0.30, 0.30, 0.30))).rotation_euler = (math.radians(-35), 0, math.radians(-30))
    b.cyl((0.3, -0.1, 2.1), 0.06, 0.01, b.m("ring", METAL), segs=12, axis="Y")
    w = b.m("wire", METAL)
    for a in (0.6, 2.7, 4.8):
        b.line((0, 0, 1.7), (math.cos(a) * 1.0, math.sin(a) * 1.0, 0), 0.006, w, segs=3)
    return 2.4, 0.6


def k_tentring(b):
    """An old tent ring: a circle of stones 3.5 m across that once held a tent's edge down, a fire scar off-centre,
    a tent peg still in the ground."""
    rng = random.Random(1351)
    pts = []
    for k in range(20):
        a = k * 2 * math.pi / 20 + rng.uniform(-0.08, 0.08)
        r = 1.7 + rng.uniform(-0.1, 0.1)
        pts.append((math.cos(a) * r, math.sin(a) * r * 0.9, 0))
    _stones(b, pts, 0.13, 1352, b.m("st", STONE))
    b.cyl((0.5, -0.3, 0.005), 0.3, 0.01, b.m("ash", (0.30, 0.28, 0.26)), segs=12)
    b.line((-1.2, -0.8, 0.0), (-1.25, -0.8, 0.18), 0.015, b.m("peg", METAL), segs=4)
    return 0.2, 1.9


TRAIL = {
    "trl_cairn": (k_cairn, ["waymark", "clue"], 1.4, 1.4),
    "trl_shrine": (k_shrine, ["lore", "clue", "landmark"], 1.6, 1.2),
    "trl_cache": (k_cache, ["water", "loot"], 1.6, 1.6),
    "trl_cart": (k_cart, ["salvage", "cover"], 3.2, 2.2),
    "trl_seat": (k_seat, ["camp", "shade"], 2.2, 1.6),
    "trl_distpost": (k_distpost, ["waymark"], 0.8, 0.8),
    "trl_mirror": (k_mirror, ["waymark", "signal"], 2.2, 2.2),
    "trl_tentring": (k_tentring, ["camp", "clue"], 3.8, 3.6),
}
T.KINDS.update(TRAIL)


if __name__ == "__main__":
    T.main()
