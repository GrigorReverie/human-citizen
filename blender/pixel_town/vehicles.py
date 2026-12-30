"""V3 world round 11c: parked vehicles for outposts and the open desert: an old flatbed truck on fat tyres, a hover
bike on its stand, a two-axle cargo trailer, a small cargo loader, a rusted car shell half in sand, a quad, a shipping
container (closed) and one standing open with crates inside. Frontier look: faded paint, dust, real scale.

Same passes, camera and atlas as the town kit (town.py). Real sizes. Built in game axes: x east, y north.

    blender -b --python vehicles.py -- <cells dir> veh_truck,... --cells      (Grigor's PC)
    python3 blender/pixel_town/vehicles.py <copy of pixel/town> --pack-cells <staged cells>   (cloud: pack)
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
TYRE = (0.13, 0.13, 0.14)
GRAPH = (0.24, 0.25, 0.27)
GLASS = (0.20, 0.26, 0.30)
DUST = (0.70, 0.62, 0.50)
AMBER = T.AMBER


def _wheel(b, x, y, z, r, w):
    b.cyl((x, y, z), r, w, b.m("tyre", TYRE), segs=16, axis="Y")
    b.cyl((x, y + (w / 2 + 0.005) * (1 if y > 0 else -1), z), r * 0.5, 0.02, b.m("hub", (0.52, 0.52, 0.50)), segs=12, axis="Y")


def k_truck(b):
    """An old flatbed truck 5.6 m long, faded teal cab, a tarp bundle and jerrycans on the bed; faces east."""
    paint = b.m("paint", (0.36, 0.52, 0.50))
    for x in (-1.8, 1.7):
        for y in (-0.85, 0.85):
            _wheel(b, x, y, 0.48, 0.48, 0.36)
    b.box((0, 0, 0.75), (5.4, 1.5, 0.25), b.m("chassis", GRAPH))
    b.box((1.9, 0, 1.35), (1.6, 1.8, 1.1), paint)
    b.box((2.35, 0, 1.6), (0.6, 1.72, 0.55), b.m("glass", GLASS))
    b.box((2.75, 0, 1.05), (0.12, 1.7, 0.5), b.m("grille", GRAPH))
    b.box((2.82, 0.6, 1.15), (0.05, 0.25, 0.14), b.m("lamp", (0.90, 0.86, 0.70)))
    b.box((2.82, -0.6, 1.15), (0.05, 0.25, 0.14), b.m("lamp", (0.90, 0.86, 0.70)))
    b.box((-0.9, 0, 1.0), (3.4, 2.0, 0.12), b.m("bed", (0.48, 0.42, 0.34)))
    for y in (-1.0, 1.0):
        b.box((-0.9, y, 1.2), (3.4, 0.06, 0.3), b.m("side", (0.40, 0.36, 0.30)))
    b.cyl((-0.6, 0.2, 1.35), 0.35, 1.6, b.m("tarp", (0.46, 0.50, 0.40)), segs=12, axis="Y")
    for k in range(3):
        b.box((-2.2 + k * 0.32, -0.6, 1.35), (0.28, 0.16, 0.45), b.m("can", (0.70, 0.30, 0.18)))
    b.box((0.3, 0, 1.9), (0.06, 1.9, 0.06), b.m("rack", GRAPH))
    return 2.0, 2.9


def k_bike(b):
    """A hover bike on its kick-stand: a long nose fairing, two lift pods, a saddle, a dusty paint job; faces east."""
    paint = b.m("paint", (0.78, 0.46, 0.20))
    b.cyl((0.0, 0, 0.75), 0.28, 2.2, paint, segs=14, axis="X")
    b.cyl((1.2, 0, 0.78), 0.2, 0.5, paint, segs=14, axis="X").scale = (1.0, 0.8, 0.8)
    for x in (-0.7, 0.8):
        b.cyl((x, 0, 0.42), 0.32, 0.18, b.m("pod", GRAPH), segs=16)
        b.cyl((x, 0, 0.33), 0.26, 0.02, b.m("podglow", (0.40, 0.70, 1.0)), segs=16, glow=True)
    b.box((-0.3, 0, 1.05), (0.8, 0.3, 0.1), b.m("saddle", (0.20, 0.16, 0.14)))
    b.box((0.75, 0, 1.15), (0.06, 0.7, 0.05), b.m("bar", GRAPH))
    b.box((1.0, 0, 1.12), (0.3, 0.32, 0.18), b.m("screen", GLASS))
    b.line((-0.2, 0.2, 0.6), (-0.35, 0.45, 0.0), 0.02, b.m("stand", GRAPH), segs=4)
    b.box((-1.05, 0, 0.8), (0.12, 0.3, 0.2), b.m("tail", AMBER), glow=True)
    return 1.3, 1.3


def k_trailer(b):
    """A two-axle cargo trailer with mesh sides, its tow bar on a jockey wheel, three crates strapped in."""
    for x in (-0.6, 0.6):
        for y in (-0.95, 0.95):
            _wheel(b, x, y, 0.36, 0.36, 0.25)
    b.box((0, 0, 0.75), (3.6, 1.7, 0.12), b.m("deck", (0.44, 0.44, 0.42)))
    for y in (-0.86, 0.86):
        b.box((0, y, 1.05), (3.6, 0.04, 0.5), b.m("mesh", (0.56, 0.56, 0.54)))
    b.line((1.8, 0, 0.72), (2.8, 0, 0.5), 0.05, b.m("bar", GRAPH), segs=4)
    b.cyl((2.7, 0.15, 0.15), 0.15, 0.08, b.m("tyre", TYRE), segs=10, axis="Y")
    cols = [(0.46, 0.40, 0.30), (0.36, 0.44, 0.34), (0.60, 0.52, 0.36)]
    for k in range(3):
        b.box((-1.1 + k * 1.1, 0, 1.15), (0.95, 1.3, 0.7), b.m("crate%d" % k, cols[k]))
    b.box((0, 0, 1.52), (3.2, 0.05, 0.03), b.m("strap", (0.86, 0.60, 0.20)))
    return 1.6, 2.0


def k_loader(b):
    """A small cargo loader: a squat body, open cage cab, forks down with a pallet on them, amber beacon (glows)."""
    paint = b.m("paint", (0.86, 0.70, 0.22))
    for x in (-0.6, 0.6):
        for y in (-0.6, 0.6):
            _wheel(b, x, y, 0.3, 0.3, 0.25)
    b.box((-0.1, 0, 0.75), (1.8, 1.2, 0.8), paint)
    b.box((-0.55, 0, 1.5), (0.9, 1.0, 0.06), b.m("cagetop", GRAPH))
    for x, y in ((-0.95, -0.45), (-0.95, 0.45), (-0.15, -0.45), (-0.15, 0.45)):
        b.line((x, y, 1.15), (x, y, 1.5), 0.03, b.m("cage", GRAPH), segs=4)
    b.box((1.0, 0, 1.2), (0.08, 0.9, 2.0), b.m("mast", GRAPH))
    for y in (-0.3, 0.3):
        b.box((1.5, y, 0.12), (1.0, 0.1, 0.05), b.m("fork", GRAPH))
    b.box((1.55, 0, 0.25), (1.1, 1.1, 0.15), b.m("pallet", (0.62, 0.50, 0.34)))
    b.cyl((-0.55, 0, 1.58), 0.07, 0.1, b.m("beacon", AMBER), segs=10, glow=True)
    return 2.2, 1.6


def k_carshell(b):
    """A rusted car shell, no wheels, half in a sand drift, doors gone, a dark empty inside."""
    rust = b.m("rust", T.RUST)
    b.box((0, 0, 0.55), (3.8, 1.7, 0.7), rust)
    b.box((-0.2, 0, 1.15), (1.9, 1.6, 0.55), rust)
    b.box((-0.2, -0.81, 1.12), (1.6, 0.02, 0.4), b.m("hole", (0.10, 0.08, 0.07)))
    b.box((0.85, 0, 1.12), (0.05, 1.5, 0.4), b.m("hole", (0.10, 0.08, 0.07)))
    b.box((0, -0.86, 0.55), (1.6, 0.02, 0.5), b.m("hole", (0.10, 0.08, 0.07)))
    N._lump(b, (1.2, 0.9, 0.0), 1.4, 891, b.m("sand", (0.74, 0.62, 0.44)), sub=2, rough=0.1, squash=(1.6, 0.9, 0.5))
    N._lump(b, (-1.6, -0.6, 0.0), 0.9, 892, b.m("sand", (0.74, 0.62, 0.44)), sub=2, rough=0.1, squash=(1.4, 1.0, 0.4))
    return 1.45, 2.1


def k_quad(b):
    """A quad bike: four fat tyres, a rack with a cool box, a whip flag; faces east."""
    paint = b.m("paint", (0.70, 0.18, 0.14))
    for x in (-0.55, 0.55):
        for y in (-0.5, 0.5):
            _wheel(b, x, y, 0.3, 0.3, 0.24)
    b.box((0, 0, 0.6), (1.5, 0.8, 0.3), paint)
    b.box((-0.1, 0, 0.85), (0.6, 0.3, 0.15), b.m("seat", (0.16, 0.14, 0.12)))
    b.box((0.55, 0, 0.95), (0.06, 0.8, 0.05), b.m("bar", GRAPH))
    b.box((-0.6, 0, 0.88), (0.4, 0.5, 0.3), b.m("box", (0.86, 0.86, 0.82)))
    b.line((-0.75, -0.3, 0.75), (-0.75, -0.3, 2.2), 0.01, b.m("whip", GRAPH), segs=3)
    b.box((-0.68, -0.3, 2.1), (0.15, 0.01, 0.1), b.m("flag", (0.86, 0.44, 0.16)))
    return 2.2, 1.0


def k_container(b):
    """A 6 m shipping container, ribbed walls in faded blue, rust streaks, doors shut (on the east end)."""
    c = b.m("box", (0.34, 0.44, 0.56))
    b.box((0, 0, 1.3), (6.0, 2.4, 2.6), c)
    for k in range(14):
        x = -2.8 + k * 0.43
        for y in (-1.21, 1.21):
            b.box((x, y, 1.3), (0.1, 0.02, 2.4), b.m("rib", (0.30, 0.40, 0.52)))
    b.box((3.01, 0, 1.3), (0.02, 2.3, 2.5), b.m("door", (0.32, 0.42, 0.54)))
    for y in (-0.5, 0.5):
        b.box((3.03, y, 1.3), (0.03, 0.05, 2.3), b.m("bar", GRAPH))
    b.box((-1.0, -1.22, 2.3), (0.6, 0.02, 0.4), b.m("rust", T.RUST))
    return 2.6, 3.1


def k_containeropen(b):
    """The same container standing open on its south side (roll door up), crates and a pallet jack inside, a lamp."""
    c = b.m("box", (0.62, 0.40, 0.22))
    b.box((0, 0.0, 0.03), (6.0, 2.4, 0.06), b.m("floor", (0.40, 0.36, 0.30)))
    b.box((0, 1.19, 1.3), (6.0, 0.03, 2.6), c)
    for x in (-2.99, 2.99):
        b.box((x, 0, 1.3), (0.03, 2.4, 2.6), c)
    b.box((0, 0, 2.6), (6.0, 2.4, 0.04), c)
    b.box((0, -1.2, 2.45), (5.8, 0.1, 0.3), b.m("roll", (0.50, 0.34, 0.20)))
    cols = [(0.46, 0.40, 0.30), (0.36, 0.44, 0.34), (0.60, 0.52, 0.36)]
    rng = random.Random(901)
    for k in range(5):
        s = rng.uniform(0.5, 0.8)
        b.box((-2.3 + k * 1.0, 0.6, s / 2 + 0.06), (s, s, s), b.m("crate%d" % (k % 3), cols[k % 3]), rot=rng.uniform(-0.2, 0.2))
    b.box((1.8, -0.2, 0.15), (1.2, 0.5, 0.1), b.m("jack", (0.80, 0.20, 0.14)))
    b.box((0, 1.05, 2.3), (0.3, 0.1, 0.08), b.m("lamp", AMBER), glow=True)
    return 2.6, 3.1


VEHICLES = {
    "veh_truck": (k_truck, ["cover", "vehicle"], 5.8, 2.2),
    "veh_bike": (k_bike, ["vehicle"], 2.6, 1.0),
    "veh_trailer": (k_trailer, ["cover", "vehicle", "loot"], 4.6, 2.2),
    "veh_loader": (k_loader, ["cover", "vehicle"], 3.2, 1.6),
    "veh_carshell": (k_carshell, ["cover", "salvage"], 4.2, 2.6),
    "veh_quad": (k_quad, ["vehicle"], 1.8, 1.4),
    "veh_container": (k_container, ["cover", "storage"], 6.2, 2.6),
    "veh_containeropen": (k_containeropen, ["cover", "storage", "light"], 6.2, 2.6),
}
T.KINDS.update(VEHICLES)


if __name__ == "__main__":
    T.main()
