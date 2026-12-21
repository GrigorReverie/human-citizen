"""V3 world round 13f: pad service gear, second set. What a frontier pad keeps round its edge for a ship like the
Brask: a towed fuel bowser, a water bowser, a fire cart, a windsock mast, a rolling maintenance scaffold, a stack of
cargo pallets, a cluster of waste and coolant drums, and an air compressor with its hose reel.

Same passes, camera and atlas as the town kit (town.py). Real sizes. Built in game axes: x east, y north.

    blender -b --python padkit2.py -- <cells dir> pd2_bowser,... --cells      (Grigor's PC)
    python3 blender/pixel_town/padkit2.py <copy of pixel/town> --pack-cells <staged cells>   (cloud: pack)
"""
import math
import os
import random
import sys

import bpy  # noqa: F401
import numpy as np  # noqa: F401

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import town as T  # noqa: E402

YEL = (0.88, 0.66, 0.18)
GREY = (0.48, 0.50, 0.50)
DARK = (0.22, 0.23, 0.24)
CREAM = (0.86, 0.84, 0.78)
RED = (0.72, 0.22, 0.16)
BLUE = (0.30, 0.44, 0.58)
WOOD = (0.50, 0.38, 0.27)
CRATE = (0.42, 0.46, 0.36)


def _wheels(b, xs, ys, r=0.3, w=0.18):
    for x in xs:
        for y in ys:
            b.cyl((x, y, r), r, w, b.m("tyre", (0.12, 0.12, 0.12)), segs=14, axis="Y")
            b.cyl((x, y + (0.1 if y > 0 else -0.1), r), r * 0.45, 0.02, b.m("hub", GREY), segs=10, axis="Y")


def _tank(b, c, r, l, m):
    """a horizontal tank along x with domed ends"""
    b.cyl(c, r, l, m, segs=18, axis="X")
    for s in (-1, 1):
        ob = b.dome((c[0] + s * l / 2, c[1], c[2]), r, r * 0.35, m, segs=16)
        ob.rotation_euler = (0, s * math.pi / 2, 0)
        ob.scale = (r, r, r * 0.35)


def k_bowser(b):
    """A towed fuel bowser: a 4 m cream tank on a two-axle trailer, hazard stripes at the ends, a drawbar, a hose
    reel and a pump box at the back, a red no-flame plate."""
    b.box((0, 0, 0.62), (4.2, 1.3, 0.16), b.m("frame", DARK))
    _tank(b, (0, 0, 1.4), 0.75, 3.4, b.m("tank", CREAM))
    for x in (-1.0, 1.0):
        b.cyl((x, 0, 1.4), 0.77, 0.08, b.m("band", YEL), segs=18, axis="X")
    _wheels(b, (-1.1, -0.4), (-0.7, 0.7), 0.36)
    b.line((2.1, 0, 0.62), (3.1, 0, 0.45), 0.05, b.m("frame", DARK))
    b.cyl((3.15, 0, 0.45), 0.08, 0.06, b.m("frame", DARK), segs=8)
    b.box((-2.25, 0, 1.0), (0.4, 1.1, 0.7), b.m("pump", GREY))
    b.cyl((-2.25, 0, 1.55), 0.3, 0.6, b.m("hose", (0.10, 0.10, 0.10)), segs=16, axis="Y")
    b.box((0.4, -0.77, 1.5), (0.5, 0.02, 0.32), b.m("plate", RED))
    b.box((0, 0, 2.18), (0.6, 0.5, 0.08), b.m("hatch", GREY))
    return 2.2, 2.2


def k_water(b):
    """A water bowser: a smaller blue tank on a single axle, a tap and a bucket hanging off it, a damp patch below."""
    b.box((0, 0, 0.5), (2.6, 1.1, 0.12), b.m("frame", DARK))
    _tank(b, (0, 0, 1.12), 0.58, 2.1, b.m("tank", BLUE))
    _wheels(b, (0.0,), (-0.62, 0.62), 0.3)
    b.line((1.3, 0, 0.5), (2.1, 0, 0.38), 0.045, b.m("frame", DARK))
    for x in (-1.0, 1.0):
        b.line((x, 0, 0.5), (x - 0.15 * x, 0, 0.0), 0.04, b.m("frame", DARK))
    b.cyl((-1.45, 0, 0.75), 0.04, 0.25, b.m("tap", GREY), segs=8, axis="X")
    b.cyl((-1.6, -0.35, 0.42), 0.14, 0.26, b.m("bucket", GREY), segs=12)
    b.cyl((-1.55, 0, 0.005), 0.35, 0.01, b.m("damp", (0.52, 0.40, 0.30)), segs=12)
    return 1.75, 1.4


def k_firecart(b):
    """A two-wheeled fire cart: two red extinguisher bottles in a frame, a hose on a hook, a sand bucket, a T handle."""
    f = b.m("frame", DARK)
    b.box((0, 0, 0.35), (0.7, 0.6, 0.06), f)
    for y in (-0.15, 0.15):
        b.cyl((0, y, 0.85), 0.14, 0.95, b.m("bottle", RED), segs=14)
        b.cyl((0, y, 1.37), 0.05, 0.1, b.m("valve", GREY), segs=8)
    b.line((-0.35, 0, 0.35), (-0.6, 0, 1.25), 0.025, f)
    b.line((-0.6, -0.25, 1.25), (-0.6, 0.25, 1.25), 0.025, f)
    _wheels(b, (0.2,), (-0.38, 0.38), 0.25, 0.08)
    b.cyl((0.35, 0.33, 0.9), 0.16, 0.08, b.m("hose", (0.10, 0.10, 0.10)), segs=14, axis="Y")
    b.cyl((-0.65, -0.2, 0.15), 0.15, 0.3, b.m("sand", RED), segs=12)
    return 1.45, 0.9


def k_windsock(b):
    """A windsock mast 6 m tall: a lattice-free steel pole with guy wires, an orange-and-white sock filled by the
    wind on a swivel ring, a red obstruction light on top."""
    p = b.m("pole", GREY)
    b.cyl((0, 0, 3.0), 0.06, 6.0, p, segs=10)
    b.box((0, 0, 0.1), (0.5, 0.5, 0.2), b.m("base", (0.62, 0.62, 0.58)))
    w = b.m("guy", DARK)
    for a in range(3):
        aa = a * 2.094 + 0.4
        b.line((0, 0, 4.2), (math.cos(aa) * 2.2, math.sin(aa) * 2.2, 0.0), 0.008, w, segs=3)
        b.box((math.cos(aa) * 2.2, math.sin(aa) * 2.2, 0.04), (0.15, 0.15, 0.08), b.m("base", (0.62, 0.62, 0.58)))
    b.cyl((0, 0, 5.55), 0.32, 0.04, p, segs=14)
    # the sock blowing east-north-east, a cone in five bands, sagging a little at its tail
    for k in range(5):
        x0 = 0.3 + k * 0.42
        r0 = 0.32 - k * 0.045
        ob = b.cyl((x0 + 0.21, 0.06 * k, 5.55 - 0.03 * k * k), r0, 0.42,
                   b.m("sock_o" if k % 2 == 0 else "sock_w", (0.92, 0.48, 0.16) if k % 2 == 0 else (0.92, 0.90, 0.86)), segs=14, axis="X")
        ob.scale = (1.0, 1.0, 1.0)
    b.cyl((0, 0, 6.08), 0.07, 0.12, b.m("lamp", (1.0, 0.25, 0.15)), segs=10, glow=True)
    return 6.2, 0.9


def k_scaffold(b):
    """A rolling maintenance scaffold 4 m tall: a yellow tube frame on four castors, two working decks, a ladder up
    one side, a safety rail round the top, a toolbag on the upper deck."""
    y = b.m("tube", YEL)
    W, D, H = 2.4, 1.4, 4.0
    for x in (-W / 2, W / 2):
        for yy in (-D / 2, D / 2):
            b.line((x, yy, 0.2), (x, yy, H + 1.0), 0.035, y, segs=6)
            b.cyl((x, yy, 0.1), 0.08, 0.1, b.m("castor", DARK), segs=10, axis="Y")
    for z in (0.3, 2.0, H, H + 1.0):
        for yy in (-D / 2, D / 2):
            b.line((-W / 2, yy, z), (W / 2, yy, z), 0.03, y, segs=6)
        for x in (-W / 2, W / 2):
            b.line((x, -D / 2, z), (x, D / 2, z), 0.03, y, segs=6)
    for z in (2.0, H):
        b.box((0, 0, z + 0.03), (W - 0.1, D - 0.1, 0.05), b.m("deck", (0.55, 0.52, 0.46)))
    for k in range(int(H / 0.35)):
        b.line((W / 2, -0.25, 0.35 + k * 0.35), (W / 2, 0.25, 0.35 + k * 0.35), 0.02, b.m("rung", DARK), segs=4)
    for (a, c) in [((-W / 2, -D / 2, 0.3), (W / 2, -D / 2, 2.0)), ((-W / 2, D / 2, 2.0), (W / 2, D / 2, H))]:
        b.line(a, c, 0.025, y, segs=6)
    b.box((-0.6, 0.2, H + 0.2), (0.45, 0.25, 0.3), b.m("bag", (0.30, 0.34, 0.26)))
    return H + 1.0, 1.4


def k_pallets(b):
    """Empty cargo pallets stacked eight high, a second stack of four with two crates on top, loose straps."""
    w = b.m("pallet", WOOD)
    for k in range(8):
        b.box((-0.8, 0, 0.07 + k * 0.15), (1.2, 1.0, 0.13), w, rot=0.04 * math.sin(k * 2.1))
    for k in range(4):
        b.box((0.65, 0.1, 0.07 + k * 0.15), (1.2, 1.0, 0.13), w, rot=0.03 * math.cos(k))
    b.box((0.45, 0.05, 0.95), (0.7, 0.7, 0.6), b.m("crate", CRATE))
    b.box((0.95, 0.15, 0.8), (0.5, 0.5, 0.3), b.m("crate2", (0.60, 0.52, 0.38)))
    s = b.m("strap", (0.85, 0.55, 0.15))
    b.line((1.4, -0.45, 0.02), (1.9, -0.9, 0.01), 0.02, s, segs=3)
    b.line((1.9, -0.9, 0.01), (1.5, -1.2, 0.01), 0.02, s, segs=3)
    return 1.25, 1.4


def k_drums(b):
    """Waste and coolant drums: nine 200 l drums in three colours on a bunded tray, one on its side, a funnel."""
    b.box((0, 0, 0.05), (2.2, 1.6, 0.1), b.m("tray", GREY))
    for y in (-0.8, 0.8):
        b.box((0, y, 0.15), (2.2, 0.05, 0.3), b.m("tray", GREY))
    for x in (-1.1, 1.1):
        b.box((x, 0, 0.15), (0.05, 1.6, 0.3), b.m("tray", GREY))
    cols = [(0.30, 0.44, 0.58), (0.86, 0.84, 0.78), (0.20, 0.36, 0.26)]
    rng = random.Random(1801)
    k = 0
    for i in range(3):
        for j in range(3):
            if (i, j) == (2, 0):
                continue
            x, y = -0.65 + i * 0.62, -0.5 + j * 0.55
            b.cyl((x, y, 0.55), 0.28, 0.88, b.m("drum%d" % (k % 3), cols[k % 3]), segs=16)
            b.cyl((x, y, 0.4), 0.285, 0.04, b.m("rib", DARK), segs=16)
            k += 1
    b.cyl((1.7, -0.9, 0.29), 0.28, 0.88, b.m("drum0", cols[0]), segs=16, axis="X")
    b.cyl((-0.65, 0.6, 1.05), 0.12, 0.18, b.m("funnel", YEL), segs=10)
    return 1.1, 1.7


def k_compressor(b):
    """An air compressor: a tank on skids, a motor block, a pressure gauge, a red hose reel on a stand beside it."""
    _tank(b, (0, 0, 0.55), 0.38, 1.4, b.m("tank", RED))
    for x in (-0.6, 0.6):
        b.box((x, 0, 0.08), (0.12, 0.9, 0.16), b.m("skid", DARK))
    b.box((0.05, 0, 1.08), (0.8, 0.5, 0.4), b.m("motor", GREY))
    b.cyl((-0.45, 0, 1.08), 0.16, 0.2, b.m("fan", DARK), segs=12, axis="X")
    b.cyl((0.55, -0.27, 0.95), 0.07, 0.03, b.m("gauge", CREAM), segs=10, axis="Y")
    b.line((1.4, 0.3, 0.0), (1.4, 0.3, 0.9), 0.03, b.m("stand", DARK))
    b.cyl((1.4, 0.3, 0.75), 0.3, 0.18, b.m("hose", RED), segs=16, axis="Y")
    b.line((1.1, 0.3, 0.6), (0.9, -0.6, 0.02), 0.02, b.m("hose", RED), segs=4)
    return 1.3, 1.2


PADKIT2 = {
    "pd2_bowser": (k_bowser, ["fuel", "pad", "cover"], 7.2, 2.2),
    "pd2_water": (k_water, ["water", "pad"], 4.4, 1.6),
    "pd2_firecart": (k_firecart, ["pad", "safety"], 1.8, 1.2),
    "pd2_windsock": (k_windsock, ["pad", "landmark", "weather"], 5.0, 5.0),
    "pd2_scaffold": (k_scaffold, ["repair", "pad", "climb"], 3.0, 1.8),
    "pd2_pallets": (k_pallets, ["cargo", "pad"], 3.4, 2.6),
    "pd2_drums": (k_drums, ["fuel", "pad", "cover"], 3.8, 2.2),
    "pd2_compressor": (k_compressor, ["repair", "pad"], 2.6, 1.4),
}
T.KINDS.update(PADKIT2)


if __name__ == "__main__":
    T.main()
