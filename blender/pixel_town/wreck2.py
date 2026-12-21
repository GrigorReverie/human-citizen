"""V3 world round 13b: more of the crash site. The drogue chute draped over rocks, the impact furrow with its sand
berms, a torn cable loom, a scatter of ration crates, a cracked canopy panel, a crumpled fuel tank with its stain,
scavengers' tarp over a pile of stripped parts, and the survivors' SOS laid out in stones.

Same passes, camera and atlas as the town kit (town.py). Real sizes. Built in game axes: x east, y north.

    blender -b --python wreck2.py -- <cells dir> wreck_drogue,... --cells      (Grigor's PC)
    python3 blender/pixel_town/wreck2.py <copy of pixel/town> --pack-cells <staged cells>   (cloud: pack)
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
import ground as G  # noqa: E402  (ragged flat plates)

C = T.C
HULL = (0.52, 0.50, 0.46)
HULL2 = (0.40, 0.39, 0.36)
SOOT = (0.12, 0.11, 0.10)
CHUTE = (0.80, 0.46, 0.26)
CHUTE2 = (0.86, 0.80, 0.68)
DUNE = (0.72, 0.52, 0.30)
GLASS = (0.30, 0.38, 0.42)
STONE = (0.56, 0.48, 0.40)
TARP = (0.40, 0.46, 0.38)


def k_drogue(b):
    """The drogue chute, 5 m of orange and cream panels, snagged over two rocks and flapping loose at one end, its
    lines trailing back towards the hull."""
    for x, s, sd in ((-1.2, 0.6, 1101), (1.0, 0.45, 1102)):
        N._lump(b, (x, 0.1, 0), s, sd, b.m("rock", STONE), squash=(1, 1, 0.8))
    bpy.ops.mesh.primitive_grid_add(x_subdivisions=24, y_subdivisions=12, size=1.0, location=(0, 0, 0))
    ob = bpy.context.object
    for v in ob.data.vertices:
        x = v.co.x * 5.0
        y = v.co.y * 2.6
        h1 = 0.95 * math.exp(-((x + 1.2) ** 2 + (y - 0.1) ** 2) / 0.5)
        h2 = 0.75 * math.exp(-((x - 1.0) ** 2 + (y - 0.1) ** 2) / 0.35)
        lift = 0.25 * max(0.0, x - 1.6) * (0.5 + 0.5 * math.sin(y * 3.0))
        v.co.x, v.co.y, v.co.z = x, y, 0.04 + max(h1, h2) + lift + 0.04 * math.sin(x * 5 + y * 3)
    ob.data.materials.append(b.m("chute", CHUTE))
    ob.data.materials.append(b.m("chute2", CHUTE2))
    for k, p in enumerate(ob.data.polygons):
        p.material_index = (int((p.center.x + 2.5) / 0.83)) % 2
    bpy.ops.object.shade_smooth()
    C.attach(ob, b.root)
    ln = b.m("line", (0.70, 0.66, 0.58))
    for k in range(5):
        b.line((-2.4, -1.0 + k * 0.5, 0.05), (-4.2, -0.2 + k * 0.1, 0.02), 0.008, ln, segs=3)
    return 1.3, 2.6


def k_furrow(b):
    """The impact furrow: a 7 m gouge in the sand, darker churned floor, raised berms either side, chunks of
    plate in it."""
    d = b.m("dune", DUNE)
    for sy in (-1, 1):
        for k in range(9):
            x = -3.2 + k * 0.8
            ob = N._lump(b, (x, sy * 1.0, -0.15), 0.55 - abs(k - 4) * 0.03, 1110 + k + (sy + 1) * 10, d, sub=2,
                         squash=(1.4, 0.8, 0.5), rough=0.15)
    b.box((0, 0, 0.005), (6.8, 1.3, 0.01), b.m("churn", (0.50, 0.38, 0.26)))
    rng = random.Random(1130)
    h = b.m("hull", HULL)
    for k in range(5):
        p = b.box((rng.uniform(-2.8, 2.8), rng.uniform(-0.4, 0.4), 0.08), (rng.uniform(0.2, 0.5), rng.uniform(0.2, 0.4), 0.03), h,
                  rot=rng.uniform(0, 3))
        p.rotation_euler = (rng.uniform(-0.5, 0.5), rng.uniform(-0.5, 0.5), rng.uniform(0, 3))
    b.box((3.3, 0, 0.01), (0.6, 1.2, 0.02), b.m("soot", SOOT))
    return 0.5, 3.6


def k_loom(b):
    """A torn cable loom: a thick bundle ripped out of the hull, splaying into coloured wires, a connector block."""
    cols = [(0.70, 0.22, 0.18), (0.20, 0.30, 0.60), (0.80, 0.70, 0.20), (0.15, 0.15, 0.15), (0.30, 0.55, 0.30)]
    rng = random.Random(1141)
    b.line((-1.2, 0, 0.1), (0.2, 0.1, 0.12), 0.08, b.m("sleeve", (0.18, 0.18, 0.18)), segs=8)
    for k in range(14):
        c = cols[k % 5]
        a = rng.uniform(-0.9, 0.9)
        l = rng.uniform(0.6, 1.3)
        mid = (0.2 + l * 0.5 * math.cos(a), 0.1 + l * 0.5 * math.sin(a), rng.uniform(0.15, 0.4))
        end = (0.2 + l * math.cos(a), 0.1 + l * math.sin(a), 0.02)
        m = b.m("wire%d" % (k % 5), c)
        b.line((0.2, 0.1, 0.12), mid, 0.012, m, segs=3)
        b.line(mid, end, 0.012, m, segs=3)
    b.box((-1.3, 0, 0.12), (0.18, 0.22, 0.16), b.m("plug", HULL2))
    return 0.45, 1.4


def k_rations(b):
    """Ration crates thrown from the split cargo pod: six small grey crates, two burst open with foil packs spilled,
    one half buried."""
    rng = random.Random(1151)
    cr = b.m("crate", (0.46, 0.48, 0.44))
    for k in range(6):
        x, y = rng.uniform(-1.4, 1.4), rng.uniform(-1.0, 1.0)
        z = 0.15 if k != 5 else 0.05
        o = b.box((x, y, z), (0.5, 0.35, 0.3), cr, rot=rng.uniform(0, 3))
        o.rotation_euler = (rng.uniform(-0.25, 0.25), rng.uniform(-0.25, 0.25), rng.uniform(0, 3))
        b.box((x, y, z + 0.155), (0.12, 0.36, 0.01), b.m("stripe", (0.80, 0.56, 0.22)), rot=o.rotation_euler.z)
    foil = b.m("foil", (0.80, 0.80, 0.76))
    for k in range(10):
        b.box((rng.uniform(-1.6, 1.6), rng.uniform(-1.2, 1.2), 0.02), (0.14, 0.09, 0.03), foil, rot=rng.uniform(0, 3))
    N._lump(b, (1.2, 0.9, -0.1), 0.5, 1159, b.m("dune", DUNE), sub=2, squash=(1.2, 1, 0.45))
    return 0.5, 1.8


def k_canopy(b):
    """A cracked canopy panel: a curved frame of glass 2.5 m long lying on its back, star cracks, sand inside."""
    fr = b.m("frame", HULL2)
    gl = b.m("glass", GLASS)
    for k in range(7):
        t = k / 6.0
        a = math.pi * (0.15 + 0.7 * t)
        b.box((math.cos(a) * 0.9, 0, 0.1 + math.sin(a) * 0.6 - 0.35), (0.3, 2.5, 0.04), gl).rotation_euler = (0, -(a - math.pi / 2), 0)
    for y in (-1.25, 0.0, 1.25):
        for k in range(6):
            t0, t1 = k / 6.0, (k + 1) / 6.0
            a0, a1 = math.pi * (0.15 + 0.7 * t0), math.pi * (0.15 + 0.7 * t1)
            b.line((math.cos(a0) * 0.92, y, math.sin(a0) * 0.62 - 0.25), (math.cos(a1) * 0.92, y, math.sin(a1) * 0.62 - 0.25), 0.04, fr, segs=5)
    cr = b.m("crack", (0.86, 0.90, 0.90))
    for k in range(6):
        a = k * 1.05
        b.line((0.1, 0.3, 0.38), (0.1 + math.cos(a) * 0.4, 0.3 + math.sin(a) * 0.4, 0.33), 0.006, cr, segs=3)
    b.box((0, -0.3, 0.02), (1.0, 1.2, 0.04), b.m("dune", DUNE))
    return 0.45, 1.4


def k_tank(b):
    """A crumpled fuel tank 2 m long, split along a seam, a dark spreading stain on the sand, a dented cap."""
    G._plate(b, (0.1, 0.0, 0.0), 1.35, b.m("stain", (0.36, 0.28, 0.22)), n=11, rng=random.Random(1160), h=0.01)
    t = b.cyl((0, 0.1, 0.38), 0.4, 2.0, b.m("tank", HULL), segs=16, axis="X")
    t.scale = (1.0, 0.75, 1.0)
    for x in (-0.6, 0.3):
        b.box((x, -0.2, 0.55), (0.3, 0.08, 0.2), b.m("dent", HULL2), rot=0.2)
    b.box((0.2, -0.17, 0.4), (1.2, 0.03, 0.04), b.m("seam", SOOT))
    b.cyl((1.05, 0.1, 0.38), 0.12, 0.06, b.m("cap", (0.66, 0.30, 0.20)), segs=10, axis="X")
    return 0.8, 1.5


def k_scavtarp(b):
    """Scavengers' cache: a green tarp tied over a pile of stripped parts on two crates, held down with rocks,
    a pry bar and a cut-off tool left by it."""
    cr = b.m("crate", (0.50, 0.42, 0.32))
    for x in (-0.7, 0.7):
        b.box((x, 0, 0.3), (1.0, 0.8, 0.6), cr)
    N._lump(b, (0, 0, 0.6), 0.7, 1171, b.m("tarp", TARP), sub=2, squash=(1.6, 0.8, 0.6), rough=0.12)
    st = b.m("rock", STONE)
    for k, (x, y) in enumerate(((-1.3, -0.5), (1.3, -0.5), (-1.3, 0.5), (1.3, 0.5))):
        N._lump(b, (x, y, 0), 0.16, 1175 + k, st, sub=2, squash=(1, 1, 0.8))
        b.line((x, y, 0.15), (x * 0.6, y * 0.8, 0.85), 0.008, b.m("rope", (0.70, 0.62, 0.46)), segs=3)
    b.line((0.4, -0.9, 0.02), (1.4, -0.7, 0.04), 0.025, b.m("bar", (0.30, 0.30, 0.32)), segs=5)
    b.box((-0.9, -0.9, 0.08), (0.35, 0.15, 0.16), b.m("tool", (0.70, 0.56, 0.18)), rot=0.4)
    return 1.3, 1.6


def k_sos(b):
    """Survivors' SOS laid out in pale stones, 6 m long, half drifted over; a burnt-out signal fire at one end."""
    st = b.m("pale", (0.84, 0.80, 0.72))
    rng = random.Random(1181)
    S = [(0.38, 0.55), (0.0, 0.66), (-0.38, 0.52), (-0.4, 0.2), (-0.05, 0.02), (0.36, -0.15), (0.4, -0.48), (0.0, -0.66),
         (-0.38, -0.56)]
    S = [p for i in range(len(S) - 1) for p in (S[i], ((S[i][0] + S[i + 1][0]) / 2, (S[i][1] + S[i + 1][1]) / 2))] + [S[-1]]
    pts = [(-2.0 + x, y) for x, y in S]
    pts += [(0.55 * math.cos(t * 2 * math.pi / 16), 0.66 * math.sin(t * 2 * math.pi / 16)) for t in range(16)]
    pts += [(2.0 + x, y) for x, y in S]
    # lay it out to read across the screen (camera right = east-south, camera up = east-north)
    pts = [(0.707 * (x + y), 0.707 * (y - x) * 1.6) for x, y in pts]
    for k, (x, y) in enumerate(pts):
        N._lump(b, (x, y, 0), rng.uniform(0.1, 0.14), 1190 + k, st, sub=2, squash=(1, 1, 0.7))
    b.cyl((-2.6, 2.6, 0.01), 0.45, 0.02, b.m("ash", (0.24, 0.22, 0.20)), segs=12)
    for k in range(4):
        a = k * 1.57 + 0.4
        b.line((-2.6, 2.6, 0.05), (-2.6 + math.cos(a) * 0.4, 2.6 + math.sin(a) * 0.4, 0.04), 0.03, b.m("char", SOOT), segs=4)
    return 0.2, 3.8


WRECK2 = {
    "wreck_drogue": (k_drogue, ["salvage", "clue", "shade"], 9.0, 5.4),
    "wreck_furrow": (k_furrow, ["clue", "ground"], 8.0, 3.2),
    "wreck_loom": (k_loom, ["salvage"], 2.8, 2.2),
    "wreck_rations": (k_rations, ["loot", "food"], 3.6, 2.6),
    "wreck_canopy": (k_canopy, ["salvage", "clue"], 2.2, 2.8),
    "wreck_tank": (k_tank, ["salvage", "danger"], 3.0, 3.0),
    "wreck_scavtarp": (k_scavtarp, ["loot", "clue", "cover"], 3.0, 2.2),
    "wreck_sos": (k_sos, ["clue", "lore"], 7.2, 7.2),
}
T.KINDS.update(WRECK2)


if __name__ == "__main__":
    T.main()
