"""V3 world round 10: the crash-site kit for wrecks (first: the Brask-class wreck at Sennet Wash 1080,-260).
A torn engine pod, a wing panel stuck in the sand, a split cargo pod with its load spilled, a snapped landing strut,
an ejected seat, the flight recorder (its red light still blinks), a pile of hull plates, and a scorched patch.

Same passes, camera and atlas as the town kit (town.py). Real sizes. Built in game axes: x east, y north.

    blender -b --python wreck.py -- <cells dir> wreck_pod,... --cells      (Grigor's PC)
    python3 blender/pixel_town/wreck.py <copy of pixel/town> --pack-cells <staged cells>   (cloud: pack)
"""
import math
import os
import random
import sys

import bpy  # noqa: F401
import numpy as np  # noqa: F401

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import town as T  # noqa: E402
import nature as N  # noqa: E402  (lumps for sand heaps)

C = T.C
HULL = (0.52, 0.50, 0.46)       # weathered Brask grey
HULL2 = (0.40, 0.39, 0.36)
SOOT = (0.12, 0.11, 0.10)
BURNT = (0.24, 0.20, 0.17)
RUST = T.RUST
SAND = (0.74, 0.62, 0.44)
RED = T.RED


def _sand(b, c, s, seed, squash=(1.6, 1.2, 0.25)):
    """sand drifted against the wreck: a low lump half sunk"""
    N._lump(b, (c[0], c[1], c[2] - s * squash[2] * 0.4), s, seed, b.m("sand", SAND), sub=2, rough=0.1, squash=squash)


def k_pod(b):
    """A torn engine pod lying on its side: ribbed nacelle, burnt intake, fan blades bent, cables hanging out."""
    hull = b.m("hull", HULL)
    soot = b.m("soot", SOOT)
    ob = b.cyl((0, 0, 1.05), 1.05, 4.2, hull, segs=24, axis="X")
    ob.rotation_euler = (0.08, math.pi / 2, 0.12)
    for k in range(5):
        r = b.cyl((-1.6 + k * 0.8, 0.0, 1.05), 1.09, 0.08, b.m("rib", HULL2), segs=24, axis="X")
        r.rotation_euler = (0.08, math.pi / 2, 0.12)
    # the torn intake end (east): black inside, ragged lip
    ob = b.cyl((2.15, 0.25, 1.1), 0.95, 0.1, soot, segs=24, axis="X")
    ob.rotation_euler = (0.08, math.pi / 2, 0.12)
    rng = random.Random(401)
    for k in range(7):
        a = k / 7 * 6.28
        b.tilt_box((2.2, 0.25 + math.cos(a) * 0.6, 1.1 + math.sin(a) * 0.6), (0.06, 0.12, 0.55), b.m("blade", (0.30, 0.30, 0.31)),
                   rx=a + rng.uniform(-0.5, 0.5), rz=rng.uniform(-0.4, 0.4))
    # exhaust end (west): scorched cone
    ob = b.cyl((-2.35, -0.25, 1.0), 0.7, 0.5, soot, segs=20, axis="X")
    ob.rotation_euler = (0.08, math.pi / 2, 0.12)
    for k in range(5):
        a = rng.uniform(0, 6.28)
        b.line((2.0, 0.25 + math.cos(a) * 0.5, 1.1 + math.sin(a) * 0.5), (2.9 + rng.uniform(0, 0.6), rng.uniform(-0.8, 1.2), 0.03),
               0.025, b.m("cable", (0.15, 0.14, 0.12) if k % 2 else (0.55, 0.25, 0.12)), segs=4)
    _sand(b, (-0.6, 0.9, 0.0), 1.3, 402)
    _sand(b, (1.2, -0.9, 0.0), 0.9, 403)
    return 2.2, 2.5


def k_wing(b):
    """A wing panel torn off at the root, one end dug into the sand, the other up in the air: a long shade line."""
    hull = b.m("hull", HULL)
    ob = b.box((0, 0, 1.6), (5.6, 1.8, 0.16), hull)
    ob.rotation_euler = (0.0, math.radians(-30), math.radians(18))
    ob = b.box((0.1, -0.1, 1.68), (5.0, 0.12, 0.1), b.m("flap", HULL2))
    ob.rotation_euler = (0.0, math.radians(-30), math.radians(18))
    # torn root: ragged plates + spars sticking out of the high end
    rng = random.Random(411)
    for k in range(5):
        b.line((2.3, -0.6 + k * 0.3, 3.0), (2.9 + rng.uniform(0, 0.5), -0.6 + k * 0.3 + rng.uniform(-0.2, 0.2), 3.3 + rng.uniform(-0.2, 0.3)),
               0.04, b.m("spar", (0.34, 0.33, 0.31)), segs=4)
    b.box((2.4, 0.5, 3.0), (0.4, 0.5, 0.05), b.m("rust", RUST), rot=0.5)
    # a faded stripe and a nav light (dead)
    ob = b.box((-0.8, 0.0, 1.0), (1.2, 1.82, 0.17), b.m("stripe", (0.62, 0.44, 0.24)))
    ob.rotation_euler = (0.0, math.radians(-30), math.radians(18))
    _sand(b, (-2.6, -0.8, 0.0), 1.2, 412)
    return 3.4, 3.0


def k_cargo(b):
    """A cargo pod split open: two shell halves, the load spilled out (crates, a ration box, loose canisters)."""
    shell = b.m("shell", (0.58, 0.54, 0.44))
    ob = b.box((-0.6, 0.0, 0.6), (2.2, 1.6, 1.2), shell, rot=0.15)
    b.box((-0.6, 0.0, 1.25), (2.2, 1.6, 0.08), b.m("shelllid", (0.50, 0.46, 0.38)), rot=0.15)
    b.box((0.55, -0.05, 0.6), (0.06, 1.5, 1.1), b.m("dark", SOOT), rot=0.15)       # the open end
    ob = b.tilt_box((1.5, 0.6, 0.35), (2.0, 1.5, 0.08), shell, rx=0.0, rz=0.6)    # the torn-off door
    ob.rotation_euler = (math.radians(12), 0, 0.6)
    rng = random.Random(421)
    cols = [(0.46, 0.40, 0.30), (0.36, 0.44, 0.34), (0.60, 0.52, 0.36)]
    for k in range(6):
        x, y = 1.0 + rng.uniform(0, 1.6), rng.uniform(-1.2, 1.0)
        s = rng.uniform(0.35, 0.6)
        b.box((x, y, s / 2), (s, s * 0.8, s), b.m("crate%d" % (k % 3), cols[k % 3]), rot=rng.uniform(0, 3))
    for k in range(5):
        ob = b.cyl((1.4 + rng.uniform(0, 1.6), rng.uniform(-1.4, -0.4), 0.1), 0.1, 0.4, b.m("can", (0.70, 0.66, 0.58)), segs=10, axis="X")
        ob.rotation_euler = (0, math.pi / 2, rng.uniform(0, 3))
    _sand(b, (-1.6, 0.7, 0.0), 1.0, 422)
    return 1.4, 2.0


def k_strut(b):
    """A snapped landing strut: the leg and its foot pad, hydraulic ram broken off, half buried."""
    steel = b.m("steel", (0.44, 0.44, 0.45))
    b.cyl((0, 0, 0.12), 0.8, 0.24, b.m("pad", HULL2), segs=18)
    ob = b.line((0, 0, 0.2), (-0.6, 0.4, 2.4), 0.16, steel, segs=10)
    b.line((0.2, -0.1, 0.25), (0.5, 0.6, 1.3), 0.08, b.m("ram", (0.62, 0.62, 0.60)), segs=8)
    b.line((0.5, 0.6, 1.3), (0.45, 0.75, 1.5), 0.05, b.m("ramend", SOOT), segs=6)
    b.box((-0.62, 0.42, 2.45), (0.4, 0.4, 0.12), b.m("break", BURNT), rot=0.4)
    _sand(b, (0.5, -0.5, 0.0), 0.8, 431)
    return 2.6, 1.0


def k_seat(b):
    """An ejected seat on its back in the sand, straps loose, its little chute torn on the ground."""
    frame = b.m("frame", (0.28, 0.28, 0.29))
    pad = b.m("seatpad", (0.40, 0.30, 0.22))
    ob = b.box((0, 0, 0.3), (0.7, 1.1, 0.12), pad)
    ob.rotation_euler = (math.radians(-14), 0, 0.3)
    ob = b.box((0, 0.6, 0.45), (0.7, 0.14, 0.5), pad)
    ob.rotation_euler = (math.radians(70), 0, 0.3)
    b.box((0, 0, 0.2), (0.8, 1.2, 0.08), frame, rot=0.3)
    for x in (-0.25, 0.25):
        b.line((x, 0.2, 0.32), (x * 2.4, -0.8, 0.02), 0.025, b.m("strap", (0.62, 0.48, 0.20)), segs=4)
    ob = b.box((0.8, -1.4, 0.03), (1.8, 1.2, 0.03), b.m("chute", (0.82, 0.48, 0.24)), rot=-0.4)
    for k in range(4):
        b.line((0.2, -0.4, 0.2), (0.3 + k * 0.4, -1.6 + k * 0.1, 0.04), 0.012, b.m("cord", (0.80, 0.76, 0.66)), segs=3)
    return 0.9, 1.5


def k_recorder(b):
    """The flight recorder: a scuffed orange box on a torn mount, its red beacon still blinking (glows at night)."""
    b.box((0, 0, 0.18), (0.42, 0.3, 0.32), b.m("orange", (0.86, 0.42, 0.14)), rot=0.4)
    b.box((0, 0, 0.36), (0.44, 0.32, 0.04), b.m("cap", (0.24, 0.22, 0.20)), rot=0.4)
    b.box((0.12, 0.05, 0.42), (0.06, 0.06, 0.06), b.m("beacon", RED), glow=True)
    b.box((-0.35, -0.1, 0.06), (0.5, 0.2, 0.1), b.m("mount", BURNT), rot=-0.3)
    b.line((0.2, 0.15, 0.2), (0.8, 0.6, 0.02), 0.02, b.m("cable", (0.55, 0.25, 0.12)), segs=4)
    _sand(b, (-0.2, 0.3, 0.0), 0.35, 441)
    return 0.5, 0.6


def k_plates(b):
    """A heap of torn hull plates and ribs, rust at the edges, sand blown in between."""
    rng = random.Random(451)
    for k in range(9):
        m = b.m("pl%d" % (k % 3), [HULL, HULL2, (0.48, 0.42, 0.36)][k % 3])
        ob = b.box((rng.uniform(-1.0, 1.0), rng.uniform(-0.7, 0.7), 0.08 + k * 0.06), (rng.uniform(0.8, 1.6), rng.uniform(0.5, 1.0), 0.05), m)
        ob.rotation_euler = (rng.uniform(-0.3, 0.3), rng.uniform(-0.3, 0.3), rng.uniform(0, 3))
    for k in range(3):
        b.line((rng.uniform(-1, 1), rng.uniform(-0.8, 0.8), 0.05), (rng.uniform(-1.2, 1.2), rng.uniform(-0.8, 0.8), rng.uniform(0.6, 1.1)),
               0.05, b.m("rib", (0.36, 0.34, 0.32)), segs=4)
    b.box((0.7, 0.3, 0.5), (0.4, 0.3, 0.04), b.m("rust", RUST), rot=1.1)
    _sand(b, (-0.8, 0.6, 0.0), 0.7, 452)
    return 1.1, 1.5


def k_scorch(b):
    """A scorched patch where something burnt: black glassy sand, charred bits, a melted panel; very low."""
    # soft-edged: three overlapping discs from brown to near-black (one flat black disc read as a hole)
    b.cyl((0, 0, 0.005), 2.2, 0.01, b.m("scorch0", (0.46, 0.38, 0.30)), segs=28)
    b.cyl((0.2, -0.1, 0.012), 1.6, 0.01, b.m("scorch", (0.32, 0.27, 0.22)), segs=24)
    b.cyl((0.35, -0.25, 0.02), 0.8, 0.01, b.m("glassy", (0.22, 0.20, 0.19)), segs=20)
    rng = random.Random(461)
    for k in range(10):
        a, d = rng.uniform(0, 6.28), rng.uniform(0.4, 2.0)
        b.box((math.cos(a) * d, math.sin(a) * d, 0.04), (rng.uniform(0.1, 0.35), rng.uniform(0.08, 0.2), 0.06), b.m("char", BURNT), rot=rng.uniform(0, 3))
    ob = b.box((-0.6, 0.6, 0.06), (0.9, 0.6, 0.04), b.m("melt", (0.36, 0.34, 0.33)), rot=0.7)
    ob.rotation_euler = (0.12, -0.08, 0.7)
    return 0.15, 2.2


WRECK = {
    "wreck_pod": (k_pod, ["cover", "salvage"], 5.0, 2.6),
    "wreck_wing": (k_wing, ["cover", "shade", "salvage"], 6.0, 2.4),
    "wreck_cargo": (k_cargo, ["cover", "loot", "salvage"], 4.2, 3.2),
    "wreck_strut": (k_strut, ["salvage"], 2.0, 2.0),
    "wreck_seat": (k_seat, ["clue"], 2.4, 2.4),
    "wreck_recorder": (k_recorder, ["clue", "light", "loot"], 1.2, 1.2),
    "wreck_plates": (k_plates, ["cover", "salvage"], 2.6, 2.0),
    "wreck_scorch": (k_scorch, ["ground"], 4.4, 4.4),
}
T.KINDS.update(WRECK)


if __name__ == "__main__":
    T.main()
