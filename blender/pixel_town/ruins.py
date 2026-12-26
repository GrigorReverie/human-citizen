"""V3 world round 10b: first-wave ruins (setting canon: a lost first wave of humans came before). Old sandstone-and-
alloy builds the desert has half swallowed: a broken wall run, a leaning comm pylon, a half-buried dome shell, a lone
door frame, toppled column drums, a glyph plate (the same violet glyph family as the cave), a buried tank, steps
going down into the sand. Clues, cover, and places to dig later.

Same passes, camera and atlas as the town kit (town.py). Real sizes. Built in game axes: x east, y north.

    blender -b --python ruins.py -- <cells dir> ruin_wall,... --cells      (Grigor's PC)
    python3 blender/pixel_town/ruins.py <copy of pixel/town> --pack-cells <staged cells>   (cloud: pack)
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
STONE = (0.70, 0.60, 0.46)      # old cast stone, sun-bleached
STONE2 = (0.60, 0.50, 0.38)
ALLOY = (0.46, 0.48, 0.47)      # first-wave alloy: dull green-grey, no paint
PATINA = (0.36, 0.46, 0.42)
SAND = (0.74, 0.62, 0.44)
GLYPH = (0.62, 0.42, 0.95)      # the cave's violet


def _sand(b, c, s, seed, squash=(1.6, 1.2, 0.3)):
    N._lump(b, (c[0], c[1], c[2] - s * squash[2] * 0.4), s, seed, b.m("sand", SAND), sub=2, rough=0.1, squash=squash)


def _block(b, c, s, m, seed, rot=0.0):
    """a worn cast block: a box with its corners knocked off (a lump squashed square)"""
    rng = random.Random(seed)
    ob = b.box(c, s, m, rot=rot + rng.uniform(-0.04, 0.04))
    return ob


def k_wall(b):
    """A broken wall run 7 m long: courses of cast blocks, the top ragged, a window gap, sand banked on the windward side."""
    rng = random.Random(501)
    st = [b.m("stone", STONE), b.m("stone2", STONE2)]
    for i in range(14):
        x = -3.25 + i * 0.5
        top = 2.6 - abs(i - 4) * 0.28 + rng.uniform(-0.3, 0.2) if i < 10 else 0.6 + rng.uniform(0, 0.5)
        z = 0.0
        row = 0
        while z < top:
            h = 0.4
            if not (3 <= i <= 4 and 1.0 < z < 1.9):          # the window gap
                _block(b, (x + (0.12 if row % 2 else 0.0), 0, z + h / 2), (0.48, 0.5, h - 0.02), st[(i + row) % 2], i * 31 + row)
            z += h
            row += 1
    for k in range(6):
        _block(b, (rng.uniform(-3, 3.5), rng.uniform(-1.4, -0.5), 0.2), (0.48, 0.5, 0.4), st[k % 2], 600 + k, rot=rng.uniform(0, 3))
    _sand(b, (0.5, 0.8, 0.0), 2.2, 502, squash=(1.8, 0.7, 0.45))
    return 2.6, 3.5


def k_pylon(b):
    """A first-wave comm pylon, a lattice mast 9 m tall leaning 12 degrees, its dish gone, one panel hanging."""
    al = b.m("alloy", ALLOY)
    lean = math.radians(12)
    top = (math.sin(lean) * 9.0, 0.0, math.cos(lean) * 9.0)
    for dx, dy in ((-0.5, -0.5), (0.5, -0.5), (0.5, 0.5), (-0.5, 0.5)):
        b.line((dx, dy, 0.0), (top[0] + dx * 0.3, dy * 0.3, top[2]), 0.06, al, segs=6)
    for k in range(8):
        t = (k + 0.5) / 8
        w = 0.5 * (1 - t * 0.7)
        cx, cz = top[0] * t, top[2] * t
        b.line((cx - w, -w, cz), (cx + w, w, cz + 0.6), 0.025, al, segs=4)
        b.line((cx + w, -w, cz), (cx - w, w, cz + 0.6), 0.025, al, segs=4)
    b.cyl((0, 0, 0.3), 0.9, 0.6, b.m("foot", STONE2), segs=12)
    ob = b.box((top[0] + 0.3, -0.3, top[2] - 1.4), (0.05, 0.8, 1.1), b.m("panel", PATINA))
    ob.rotation_euler = (0.3, 0.2, 0.4)
    b.box((top[0], 0, top[2] + 0.05), (0.3, 0.3, 0.1), b.m("cap", PATINA))
    return 9.2, 1.0


def k_dome(b):
    """A dome shell 8 m across, half sunk in the sand and broken open on the camera side: ribs, a dark inside."""
    st = b.m("stone", STONE)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=16, radius=4.0, location=(0, 0, -1.2))
    ob = bpy.context.object
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    # cut the bottom and a ragged hole facing south-west (the camera)
    kill = []
    for v in bm.verts:
        co = v.co
        if co.z < 1.2:
            kill.append(v)
        elif co.x + co.y < -1.8 and co.z < 3.4 + 0.4 * math.sin(co.x * 3.0):
            kill.append(v)
    bmesh.ops.delete(bm, geom=kill, context="VERTS")
    bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=0.25)
    bm.to_mesh(ob.data)
    bm.free()
    ob.data.materials.append(st)
    bpy.ops.object.shade_smooth()
    C.attach(ob, b.root)
    b.cyl((0, 0, 0.02), 3.6, 0.04, b.m("dark", (0.16, 0.13, 0.11)), segs=24)
    for k in range(6):
        a = k / 6 * 6.28 + 0.3
        b.line((math.cos(a) * 3.85, math.sin(a) * 3.85, 0.0), (math.cos(a) * 2.6, math.sin(a) * 2.6, 2.4), 0.09, b.m("rib", ALLOY), segs=6)
    _sand(b, (1.5, 2.5, 0.0), 2.6, 511, squash=(1.6, 1.0, 0.5))
    _sand(b, (-3.0, 1.0, 0.0), 1.8, 512)
    return 3.0, 4.2


def k_door(b):
    """A lone door frame (2.4 m, first-wave doors ran a little taller) standing with nothing round it; sand to the sill."""
    st = b.m("stone", STONE)
    b.box((-0.75, 0, 1.3), (0.4, 0.5, 2.6), st)
    b.box((0.75, 0, 1.3), (0.4, 0.5, 2.6), st)
    b.box((0, 0, 2.75), (1.9, 0.55, 0.35), b.m("lintel", STONE2))
    b.box((0, -0.27, 2.75), (0.5, 0.02, 0.2), b.m("glyph", GLYPH), glow=True)
    b.box((0.35, 0.1, 1.1), (0.05, 0.5, 2.2), b.m("doorleaf", PATINA), rot=0.5)
    _sand(b, (0, 0.2, 0.0), 1.3, 521, squash=(1.6, 1.0, 0.3))
    return 3.0, 1.2


def k_columns(b):
    """Toppled column drums in a line where a colonnade fell, one still standing to 3 m."""
    st = [b.m("stone", STONE), b.m("stone2", STONE2)]
    b.cyl((-2.0, 0.6, 1.5), 0.42, 3.0, st[0], segs=16)
    b.cyl((-2.0, 0.6, 3.05), 0.5, 0.12, st[1], segs=16)
    rng = random.Random(531)
    for k in range(5):
        ob = b.cyl((-1.0 + k * 0.9, -0.2 + rng.uniform(-0.3, 0.3), 0.42), 0.42, 0.85, st[k % 2], segs=16, axis="X")
        ob.rotation_euler = (0, math.pi / 2, rng.uniform(-0.4, 0.4))
    _sand(b, (1.2, 0.8, 0.0), 1.4, 532)
    return 3.1, 2.6


def k_plate(b):
    """A glyph plate: a slab tipped against a block, a ring of the cave's violet glyphs that glow faintly at night."""
    st = b.m("stone", STONE2)
    ob = b.box((0, 0.1, 0.75), (1.4, 0.2, 1.5), b.m("slab", STONE))
    ob.rotation_euler = (math.radians(-18), 0, 0.2)
    b.box((0, 0.45, 0.3), (0.9, 0.5, 0.6), st, rot=0.2)
    g = b.m("glyph", GLYPH)
    for k in range(8):
        a = k / 8 * 6.28
        ob = b.box((math.cos(a) * 0.4, -0.02, 0.8 + math.sin(a) * 0.4), (0.12, 0.03, 0.05), g, glow=True)
        ob.rotation_euler = (math.radians(-18), a, 0.2)
    return 1.5, 0.9


def k_tank(b):
    """A first-wave tank lying half buried, its patina streaked, a valve wheel on top, a hatch rusted open."""
    ob = b.cyl((0, 0, 0.5), 1.1, 4.4, b.m("tank", PATINA), segs=24, axis="X")
    ob.rotation_euler = (0, math.pi / 2, 0.25)
    b.cyl((0.4, 0.1, 1.62), 0.3, 0.08, b.m("wheel", ALLOY), segs=12)
    b.cyl((0.4, 0.1, 1.55), 0.06, 0.2, b.m("wheel", ALLOY), segs=6)
    b.cyl((-0.9, -0.25, 1.55), 0.35, 0.06, b.m("hatch", (0.24, 0.20, 0.17)), segs=12)
    _sand(b, (0, -1.0, 0.0), 2.0, 541, squash=(1.8, 0.9, 0.45))
    _sand(b, (0.5, 1.1, 0.0), 1.8, 542, squash=(1.8, 0.8, 0.4))
    return 1.7, 2.4


def k_stairs(b):
    """Steps going down into the sand between two low walls: the top of something buried (dig it out later)."""
    st = [b.m("stone", STONE), b.m("stone2", STONE2)]
    for k in range(5):
        b.box((0, 1.0 - k * 0.45, -0.15 - k * 0.0), (1.6, 0.45, 0.3), st[k % 2])
    for x in (-1.0, 1.0):
        b.box((x, 0.0, 0.25), (0.35, 2.8, 0.5 + (0.2 if x > 0 else 0.0)), st[1])
    b.box((0, -1.55, -0.2), (1.6, 0.35, 0.1), b.m("dark", (0.15, 0.12, 0.10)))
    _sand(b, (0.2, -0.3, -0.1), 0.9, 551, squash=(1.4, 1.4, 0.3))
    return 0.8, 1.8


RUINS = {
    "ruin_wall": (k_wall, ["cover", "ruin", "clue"], 7.4, 2.4),
    "ruin_pylon": (k_pylon, ["ruin", "landmark", "climb"], 3.6, 2.0),
    "ruin_dome": (k_dome, ["ruin", "shelter", "landmark"], 8.6, 8.6),
    "ruin_door": (k_door, ["ruin", "clue"], 2.6, 1.6),
    "ruin_columns": (k_columns, ["cover", "ruin"], 6.0, 2.6),
    "ruin_plate": (k_plate, ["clue", "light", "ruin"], 1.8, 1.4),
    "ruin_tank": (k_tank, ["cover", "salvage", "ruin"], 5.0, 3.0),
    "ruin_stairs": (k_stairs, ["ruin", "dig", "clue"], 2.6, 3.4),
}
T.KINDS.update(RUINS)


if __name__ == "__main__":
    T.main()
