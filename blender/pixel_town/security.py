"""V3 world round 11h: frontier security for outposts and camps. A sandbag wall, a timber watch tower with a roof,
a spotlight mast (lamp glows), a checkpoint boom gate with a hut, a run of mesh fence on posts, a concrete jersey
barrier pair, a drone dock box on legs, a hazard warning sign.

Same passes, camera and atlas as the town kit (town.py). Real sizes. Built in game axes: x east, y north.

    blender -b --python security.py -- <cells dir> sec_sandbags,... --cells      (Grigor's PC)
    python3 blender/pixel_town/security.py <copy of pixel/town> --pack-cells <staged cells>   (cloud: pack)
"""
import math
import os
import random
import sys

import bpy  # noqa: F401
import numpy as np  # noqa: F401

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import town as T  # noqa: E402

C = T.C
SAND = (0.70, 0.60, 0.42)
TIMBER = (0.48, 0.37, 0.26)
STEEL = (0.46, 0.47, 0.46)
CONC = (0.66, 0.64, 0.60)
AMBER = (0.92, 0.62, 0.16)
LAMP = (1.0, 0.90, 0.70)


def k_sandbags(b):
    """A curved sandbag wall three courses high, 4 m long, bags staggered and slumped."""
    rng = random.Random(5001)
    for row in range(3):
        n = 8 - row
        for k in range(n):
            t = (k + 0.5 * (row % 2)) / 7.0 - 0.5
            x = t * 4.0
            y = 0.25 * (2 * t) ** 2
            bag = b.box((x, y, 0.13 + row * 0.24), (0.52, 0.32, 0.22), b.m("bag%d" % (k % 2), SAND if k % 2 else (0.64, 0.55, 0.38)), rot=math.atan(t) * 0.8 + rng.uniform(-0.08, 0.08))
            bpy.ops.object.select_all(action="DESELECT")
            bag.select_set(True)
            bpy.context.view_layer.objects.active = bag
            bpy.ops.object.modifier_add(type="BEVEL")
            bag.modifiers[-1].width = 0.06
            bag.modifiers[-1].segments = 2
    return 0.75, 2.1


def k_watchtower(b):
    """A 6 m timber watch tower: four braced legs, a ladder, a railed platform and a tin roof."""
    h = 4.2
    for sx in (-1, 1):
        for sy in (-1, 1):
            b.line((sx * 1.3, sy * 1.3, 0), (sx * 1.0, sy * 1.0, h), 0.09, b.m("leg", TIMBER))
    for z0, z1 in ((0.3, 2.1), (2.1, 3.9)):
        for (a, c) in (((-1.25, -1.25), (1.12, -1.12)), ((1.25, -1.25), (-1.12, -1.12)), ((-1.25, 1.25), (-1.12, -1.12)), ((-1.25, -1.25), (-1.12, 1.12))):
            b.line((a[0], a[1], z0), (c[0], c[1], z1), 0.04, b.m("brace", TIMBER))
    b.box((0, 0, h), (2.6, 2.6, 0.12), b.m("deck", (0.54, 0.42, 0.30)))
    for x in (-1.25, 1.25):
        b.box((x, 0, h + 0.55), (0.06, 2.6, 0.06), b.m("rail", TIMBER))
    for y in (-1.25, 1.25):
        b.box((0, y, h + 0.55), (2.6, 0.06, 0.06), b.m("rail", TIMBER))
    b.box((0, -1.27, h + 0.3), (2.6, 0.04, 0.5), b.m("board", (0.50, 0.40, 0.30)))
    for sx in (-1, 1):
        for sy in (-1, 1):
            b.cyl((sx * 1.2, sy * 1.2, h + 1.1), 0.05, 2.2, b.m("post", TIMBER), segs=6)
    roof = b.box((0, 0, h + 2.25), (3.2, 3.2, 0.06), b.m("tin", (0.52, 0.54, 0.54)))
    roof.rotation_euler = (math.radians(-8), 0, 0)
    for y in (-0.2, 0.2):
        b.line((1.6, y, 0), (1.25, y, h), 0.03, b.m("ladder", (0.40, 0.40, 0.40)))
    for k in range(13):
        z = 0.3 + k * 0.3
        x = 1.6 - 0.35 * z / h
        b.box((x, 0, z), (0.04, 0.44, 0.03), b.m("ladder", (0.40, 0.40, 0.40)))
    b.box((-0.6, 0.6, h + 0.3), (0.5, 0.4, 0.5), b.m("crate", (0.40, 0.44, 0.34)))
    return h + 2.4, 1.6


def k_spotmast(b):
    """A 7 m mast on a weighted base with two floodlights angled down, a junction box and cable."""
    b.box((0, 0, 0.2), (1.2, 1.2, 0.4), b.m("base", CONC))
    b.cyl((0, 0, 3.6), 0.09, 6.6, b.m("mast", STEEL), segs=10)
    b.box((0, 0, 6.9), (1.2, 0.12, 0.1), b.m("bar", STEEL))
    for x in (-0.45, 0.45):
        hd = b.box((x, -0.15, 6.8), (0.42, 0.25, 0.32), b.m("head", (0.24, 0.25, 0.26)))
        hd.rotation_euler = (math.radians(30), 0, 0)
        g = b.box((x, -0.29, 6.72), (0.36, 0.02, 0.26), b.m("lens", LAMP), glow=True)
        g.rotation_euler = (math.radians(30), 0, 0)
    b.box((0.0, -0.12, 1.3), (0.3, 0.14, 0.4), b.m("jbox", (0.30, 0.34, 0.30)))
    b.line((0.0, -0.1, 1.1), (0.9, -0.9, 0.02), 0.025, b.m("cable", (0.12, 0.12, 0.12)))
    return 7.1, 0.8


def k_gate(b):
    """A checkpoint: a striped boom across a 5 m lane on a counterweighted post, and a small guard hut with a window."""
    b.box((-3.2, 0, 0.6), (0.4, 0.4, 1.2), b.m("post", (0.34, 0.36, 0.36)))
    b.box((-3.2, 0, 1.2), (0.6, 0.3, 0.2), b.m("pivot", (0.30, 0.30, 0.30)))
    for k in range(10):
        b.box((-2.7 + k * 0.5 + 0.25, 0, 1.25), (0.5, 0.1, 0.1), b.m("boom%d" % (k % 2), AMBER if k % 2 == 0 else (0.90, 0.90, 0.88)))
    b.box((-3.7, 0, 1.25), (0.5, 0.18, 0.25), b.m("weight", (0.26, 0.26, 0.26)))
    b.box((2.8, 0, 0.58), (0.3, 0.3, 1.16), b.m("rest", (0.34, 0.36, 0.36)))
    b.box((2.8, 0, 1.18), (0.36, 0.36, 0.06), b.m("cap", AMBER))
    b.box((-4.8, 0.3, 1.2), (1.8, 1.8, 2.4), b.m("hut", (0.62, 0.62, 0.58)))
    b.box((-4.8, 0.3, 2.45), (2.0, 2.0, 0.1), b.m("roof", (0.40, 0.40, 0.40)))
    b.box((-4.8, -0.61, 1.5), (1.2, 0.02, 0.6), b.m("win", (0.30, 0.42, 0.50)))
    b.box((-3.89, 0.3, 1.0), (0.02, 0.8, 1.9), b.m("door", (0.44, 0.40, 0.34)))
    return 2.5, 2.8


def k_fence(b):
    """An 8 m run of chain mesh fence on steel posts with a slack top wire and a sagging panel."""
    for k in range(5):
        x = -4.0 + k * 2.0
        b.cyl((x, 0, 1.0), 0.04, 2.0, b.m("post", STEEL), segs=8)
    wire = b.m("wire", (0.50, 0.52, 0.52))
    for k in range(8):
        z = 0.15 + k * 0.25
        sag = 0.12 if k < 7 else 0.0
        for j in range(4):
            x0 = -4.0 + j * 2.0
            b.line((x0, 0, z), (x0 + 1.0, 0, z - sag * (1 if j == 2 else 0.3)), 0.018, wire, segs=4)
            b.line((x0 + 1.0, 0, z - sag * (1 if j == 2 else 0.3)), (x0 + 2.0, 0, z), 0.018, wire, segs=4)
    for k in range(16):
        x = -3.75 + k * 0.5
        b.line((x, 0, 0.1), (x, 0, 1.9), 0.01, wire, segs=4)
    return 2.0, 4.2


def k_barrier(b):
    """Two concrete jersey barriers end to end, one knocked askew, faded hazard paint at the ends."""
    for k, (x, rot) in enumerate(((-1.05, 0.0), (1.1, 0.12))):
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(x, 0, 0.4))
        ob = bpy.context.object
        ob.scale = (2.0, 0.6, 0.8)
        ob.rotation_euler = (0, 0, rot)
        bm = T.bmesh.new()
        bm.from_mesh(ob.data)
        for v in bm.verts:
            if v.co.z > 0:
                v.co.y *= 0.4
        bm.to_mesh(ob.data)
        bm.free()
        ob.data.materials.append(b.m("conc", CONC))
        C.attach(ob, b.root)
        b.box((x + 0.95 * math.cos(rot), 0.95 * math.sin(rot), 0.4), (0.1, 0.45, 0.6), b.m("hazard", AMBER), rot=rot)
    return 0.8, 2.2


def k_dronedock(b):
    """A drone dock: a weatherproof box on legs with its lid open and a small quad drone sitting on the pad."""
    for sx in (-1, 1):
        for sy in (-1, 1):
            b.box((sx * 0.55, sy * 0.45, 0.35), (0.08, 0.08, 0.7), b.m("leg", STEEL))
    b.box((0, 0, 0.85), (1.3, 1.1, 0.35), b.m("box", (0.82, 0.80, 0.76)))
    lid = b.box((0, 0.7, 1.35), (1.3, 0.05, 1.0), b.m("lid", (0.82, 0.80, 0.76)))
    lid.rotation_euler = (math.radians(-15), 0, 0)
    b.box((0, -0.1, 1.04), (1.0, 0.8, 0.02), b.m("pad", (0.24, 0.26, 0.28)))
    b.box((0, -0.1, 1.1), (0.22, 0.22, 0.08), b.m("drone", (0.20, 0.22, 0.24)))
    for sx in (-1, 1):
        for sy in (-1, 1):
            b.line((0, -0.1, 1.1), (sx * 0.25, -0.1 + sy * 0.25, 1.12), 0.015, b.m("arm", (0.20, 0.22, 0.24)))
            b.cyl((sx * 0.25, -0.1 + sy * 0.25, 1.15), 0.11, 0.01, b.m("prop", (0.60, 0.62, 0.64)), segs=12)
    b.box((0.5, -0.56, 0.95), (0.12, 0.02, 0.06), b.m("led", (0.3, 1.0, 0.4)), glow=True)
    return 1.8, 0.9


def k_warnsign(b):
    """A hazard sign on two posts: a bold triangle and three lines of stencil, bullet-pocked."""
    for x in (-0.5, 0.5):
        b.cyl((x, 0, 0.9), 0.04, 1.8, b.m("post", STEEL), segs=8)
    b.box((0, -0.03, 1.5), (1.3, 0.03, 0.8), b.m("plate", (0.90, 0.86, 0.70)))
    bpy.ops.mesh.primitive_cone_add(vertices=3, radius1=0.25, radius2=0.0, depth=0.02, location=(-0.35, -0.06, 1.55))
    tri = bpy.context.object
    tri.rotation_euler = (math.pi / 2, 0, 0)
    tri.data.materials.append(b.m("tri", AMBER))
    C.attach(tri, b.root)
    for k in range(3):
        b.box((0.2, -0.05, 1.7 - k * 0.15), (0.6, 0.01, 0.06), b.m("text", (0.18, 0.16, 0.14)))
    rng = random.Random(5081)
    for k in range(5):
        b.cyl((rng.uniform(-0.55, 0.55), -0.05, rng.uniform(1.2, 1.85)), 0.02, 0.01, b.m("hole", (0.10, 0.09, 0.08)), segs=6, axis="Y")
    return 1.9, 0.7


SECURITY = {
    "sec_sandbags": (k_sandbags, ["cover", "town", "camp"], 4.4, 1.2),
    "sec_watchtower": (k_watchtower, ["climb", "lookout", "town"], 3.2, 3.2),
    "sec_spotmast": (k_spotmast, ["light", "town"], 1.4, 1.4),
    "sec_gate": (k_gate, ["town"], 7.4, 2.2),
    "sec_fence": (k_fence, ["town"], 8.2, 0.4),
    "sec_barrier": (k_barrier, ["cover", "town"], 4.6, 1.0),
    "sec_dronedock": (k_dronedock, ["scan", "town"], 1.6, 1.6),
    "sec_warnsign": (k_warnsign, ["clue", "town"], 1.4, 0.4),
}
T.KINDS.update(SECURITY)


if __name__ == "__main__":
    T.main()
