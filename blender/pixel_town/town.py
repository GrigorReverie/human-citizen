"""Pixel pivot phase 2: town and outpost buildings as library pieces (Halden's outpost first, then TownPlan kinds).

  python3 blender/pixel_town/town.py <out: godot-game/game/pixel/town> [kind,kind,...]

Same passes and colour rules as blender/pixel_critters/critters.py (imported): flat display colour, camera-space
normal, height. Two more passes per building:
  glow  windows and door lamps (white = lit at night)  -> stored in the nh atlas alpha (255 = dark, 0 = full glow)
  top   straight-down heights (R top / range, A coverage) -> the true-shape shadow card in the height buffer
Buildings are made in game axes (X east, Y north = game -z, Z up), doors facing south (the camera side), at real
sizes: doors 2.2 m, storeys 3 m. The camera is the game's corner view (35 deg down, yaw -45). 6 cm per texel.
Writes town_col.png, town_nh.png, town_pieces.json (+ top/<id>_hb.png); PixelPieces merges it like blender_pieces.
"""
import json
import math
import os
import random
import sys

import bpy
import bmesh  # noqa: F401,E402 (after bpy)
import numpy as np
from mathutils import Vector
from PIL import Image

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "pixel_critters"))
import critters as C  # noqa: E402

MPP = 0.06
TOP_MPP = 0.08
SS = 3
PITCH = 35.0
RANGE = 24.0

# style guide palette (display colours)
ALLOY = (0.74, 0.72, 0.66)
ALLOY2 = (0.66, 0.62, 0.54)
OCHRE = (0.72, 0.56, 0.34)
SAND = (0.80, 0.70, 0.52)
GRAPHITE = (0.24, 0.25, 0.27)
STEEL = (0.52, 0.54, 0.56)
RUST = (0.55, 0.32, 0.20)
SLATE = (0.36, 0.42, 0.48)
GLASS = (0.20, 0.27, 0.32)
AMBER = (0.98, 0.70, 0.32)
RED = (0.72, 0.22, 0.16)
DIRT = (0.56, 0.46, 0.34)
WOOD = (0.50, 0.38, 0.26)
CLOTH = (0.60, 0.52, 0.40)


class B:
    """One building being made: every object goes under root; glow objects are remembered for the glow pass."""
    def __init__(self):
        self.root = C.empty("root", (0, 0, 0))
        self.glow = []
        self.mats = {}

    def m(self, key, rgb, **kw):
        if key not in self.mats:
            self.mats[key] = C.mat(key, rgb, **kw)
        return self.mats[key]

    def box(self, c, s, m, glow=False, rot=0.0):
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=c)
        ob = bpy.context.object
        ob.scale = s
        ob.rotation_euler = (0, 0, rot)
        ob.data.materials.append(m)
        C.attach(ob, self.root)
        if glow:
            self.glow.append(ob)
        return ob

    def tilt_box(self, c, s, m, rx=0.0, rz=0.0):
        ob = self.box(c, s, m)
        ob.rotation_euler = (rx, 0, rz)
        return ob

    def cyl(self, c, r, h, m, segs=16, glow=False, axis="Z"):
        bpy.ops.mesh.primitive_cylinder_add(vertices=segs, radius=r, depth=h, location=c)
        ob = bpy.context.object
        if axis == "X":
            ob.rotation_euler = (0, math.pi / 2, 0)
        elif axis == "Y":
            ob.rotation_euler = (math.pi / 2, 0, 0)
        ob.data.materials.append(m)
        bpy.ops.object.shade_smooth_by_angle(angle=math.radians(50))   # round walls, hard rims (caps keep their own normal)
        C.attach(ob, self.root)
        if glow:
            self.glow.append(ob)
        return ob

    def dome(self, c, r, h, m, segs=24):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=segs, ring_count=segs // 2, radius=1.0, location=c)
        ob = bpy.context.object
        bm = bmesh.new()
        bm.from_mesh(ob.data)
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.z < -0.01], context="VERTS")
        bm.to_mesh(ob.data)
        bm.free()
        ob.scale = (r, r, h)
        ob.data.materials.append(m)
        bpy.ops.object.shade_smooth()
        C.attach(ob, self.root)
        return ob

    def line(self, a, b, r, m, segs=6):
        a = Vector(a)
        b = Vector(b)
        d = b - a
        bpy.ops.mesh.primitive_cylinder_add(vertices=segs, radius=r, depth=d.length, location=(a + b) / 2)
        ob = bpy.context.object
        ob.rotation_euler = d.to_track_quat("Z", "Y").to_euler()
        ob.data.materials.append(m)
        C.attach(ob, self.root)
        return ob


# ------------------------------------------------------------------ shared parts
def prefab(b, cx, cy, w, d, h, wall, seed, roof=GRAPHITE, seams=1.2, plinth=True):
    """A prefab module: walls with panel seams, a dark plinth, a roof cap with a lip. Returns the roof height."""
    rng = random.Random(seed)
    mw = b.m("wall%s" % str(wall), DIRT, grad=(wall, 1.6))
    seam = b.m("seam%s" % str(wall), tuple(x * 0.78 for x in wall))
    b.box((cx, cy, h / 2), (w, d, h), mw)
    if plinth:
        b.box((cx, cy, 0.15), (w + 0.12, d + 0.12, 0.3), b.m("plinth", (0.30, 0.29, 0.27)))
    n = max(1, int(w / seams))
    for i in range(1, n):
        x = cx - w / 2 + i * w / n
        b.box((x, cy - d / 2 - 0.02, h / 2), (0.06, 0.04, h - 0.1), seam)
    n2 = max(1, int(d / seams))
    for i in range(1, n2):
        y = cy - d / 2 + i * d / n2
        b.box((cx - w / 2 - 0.02, y, h / 2), (0.04, 0.06, h - 0.1), seam)
    # a few weathered panels
    for i in range(3):
        if rng.random() < 0.7:
            x = cx - w / 2 + rng.uniform(0.6, w - 0.6)
            b.box((x, cy - d / 2 - 0.025, rng.uniform(0.6, h - 0.8)), (w / max(n, 1) * 0.9, 0.03, rng.uniform(0.8, 1.6)),
                  b.m("patch%s" % str(wall), tuple(x * 0.9 for x in wall)))
    mr = b.m("roof", roof)
    b.box((cx, cy, h + 0.12), (w + 0.3, d + 0.3, 0.24), mr)
    b.box((cx, cy, h + 0.3), (w + 0.1, d + 0.1, 0.12), b.m("roof2", tuple(x * 1.15 for x in roof)))
    # roof membrane seams, patched sheets and dust drifted against the lip
    rs = b.m("roofseam", tuple(x * 0.8 for x in roof))
    for i in range(1, int(d / 1.5)):
        y = cy - d / 2 + i * 1.5
        b.box((cx, y, h + 0.365), (w, 0.05, 0.01), rs)
    for i in range(4):
        if rng.random() < 0.8:
            b.box((cx + rng.uniform(-w / 2 + 1, w / 2 - 1), cy + rng.uniform(-d / 2 + 1, d / 2 - 1), h + 0.37),
                  (rng.uniform(1.0, 2.4), rng.uniform(0.8, 1.4), 0.01), b.m("roofpatch", tuple(x * 1.3 for x in roof)))
    dust = b.m("roofdust", (0.62, 0.52, 0.40))
    b.box((cx, cy - d / 2 + 0.25, h + 0.37), (w - 0.2, 0.35, 0.012), dust)
    b.box((cx - w / 2 + 0.25, cy, h + 0.37), (0.35, d - 0.2, 0.012), dust)
    # rust streaks running down from the roof lip
    st = b.m("streak", tuple(x * 0.82 for x in wall), grad=(RUST, 0.0) and None)
    for i in range(int(w / 2.5)):
        if rng.random() < 0.6:
            x = cx - w / 2 + rng.uniform(0.4, w - 0.4)
            ln = rng.uniform(0.6, 1.8)
            b.box((x, cy - d / 2 - 0.022, h - ln / 2), (rng.uniform(0.08, 0.2), 0.02, ln), st)
    return h + 0.36


def door(b, x, y, face="S", w=1.1, lamp=True, col=GRAPHITE):
    """A 2.2 m door on the south (-Y) or west (-X) face at x / y, with frame, step and a lamp above."""
    fr = b.m("frame", STEEL)
    dk = b.m("door%s" % str(col), col)
    if face == "S":
        b.box((x, y - 0.03, 1.15), (w + 0.24, 0.08, 2.42), fr)
        b.box((x, y - 0.08, 1.1), (w, 0.06, 2.2), dk)
        b.box((x, y - 0.45, 0.08), (w + 0.6, 0.8, 0.16), b.m("step", (0.42, 0.41, 0.39)))
        if lamp:
            b.box((x, y - 0.2, 2.55), (0.36, 0.3, 0.12), b.m("lamp_house", GRAPHITE))
            b.box((x, y - 0.24, 2.47), (0.26, 0.2, 0.05), b.m("lampglow", AMBER), glow=True)
    else:
        b.box((x - 0.03, y, 1.15), (0.08, w + 0.24, 2.42), fr)
        b.box((x - 0.08, y, 1.1), (0.06, w, 2.2), dk)
        b.box((x - 0.45, y, 0.08), (0.8, w + 0.6, 0.16), b.m("step", (0.42, 0.41, 0.39)))
        if lamp:
            b.box((x - 0.2, y, 2.55), (0.3, 0.36, 0.12), b.m("lamp_house", GRAPHITE))
            b.box((x - 0.24, y, 2.47), (0.2, 0.26, 0.05), b.m("lampglow", AMBER), glow=True)


def window(b, x, y, z, w=1.4, h=1.0, face="S", lit=True):
    fr = b.m("wframe", GRAPHITE)
    gl = b.m("glass", GLASS)
    if face == "S":
        b.box((x, y - 0.03, z), (w + 0.16, 0.06, h + 0.16), fr)
        b.box((x, y - 0.07, z), (w, 0.04, h), gl, glow=lit)
        b.box((x, y - 0.12, z - h / 2 - 0.06), (w + 0.2, 0.14, 0.06), fr)
    else:
        b.box((x - 0.03, y, z), (0.06, w + 0.16, h + 0.16), fr)
        b.box((x - 0.07, y, z), (0.04, w, h), gl, glow=lit)
        b.box((x - 0.12, y, z - h / 2 - 0.06), (0.14, w + 0.2, 0.06), fr)


def roof_unit(b, x, y, z, s=1.0):
    b.box((x, y, z + 0.4 * s), (1.6 * s, 1.1 * s, 0.8 * s), b.m("unit", STEEL))
    b.cyl((x + 0.3 * s, y, z + 0.81 * s), 0.38 * s, 0.04, b.m("fan", GRAPHITE), segs=12)


def vent(b, x, y, z):
    b.cyl((x, y, z + 0.35), 0.12, 0.7, b.m("pipe", STEEL), segs=8)
    b.cyl((x, y, z + 0.74), 0.18, 0.08, b.m("pipecap", GRAPHITE), segs=8)


# ------------------------------------------------------------------ kinds (footprint w x d metres, origin at centre)
def k_office(b):
    """Halden's two-storey cargo office, 12 x 6 x 6 m."""
    top = prefab(b, 0, 0, 12, 6, 6.0, ALLOY, 1)
    b.box((0, -3.04, 3.0), (12.05, 0.08, 0.14), b.m("band", GRAPHITE))
    door(b, -3.5, -3.0)
    b.box((-3.5, -3.3, 2.4), (1.8, 0.6, 0.08), b.m("awning", RED))
    for wx in (-0.5, 2.2, 4.6):
        window(b, wx, -3.0, 1.4)
    for wx in (-4.6, -2.0, 0.6, 3.2):
        window(b, wx, -3.0, 4.3)
    window(b, -6.0, -1.2, 1.4, face="W")
    window(b, -6.0, 1.2, 4.3, face="W")
    window(b, -6.0, -1.2, 4.3, face="W")
    roof_unit(b, 3.5, 1.0, top)
    vent(b, -4.0, 1.6, top)
    vent(b, -3.4, 1.6, top)
    # sign board
    b.box((1.0, -3.12, 5.55), (3.2, 0.08, 0.5), b.m("sign", OCHRE))
    return 6.6, 2.8


def k_dome(b):
    """Habitat dome, 10 m across, airlock porch to the south."""
    wall = b.m("domewall", DIRT, grad=(ALLOY2, 1.4))
    b.cyl((0, 0, 0.12), 5.3, 0.24, b.m("plinth", (0.30, 0.29, 0.27)), segs=40)
    b.dome((0, 0, 0.2), 5.0, 4.8, wall, segs=32)
    rib = b.m("rib", tuple(x * 0.8 for x in ALLOY2))
    for i in range(8):
        a = i * math.pi / 8
        bpy.ops.mesh.primitive_torus_add(major_radius=5.02, minor_radius=0.05, major_segments=48, minor_segments=4,
                                         location=(0, 0, 0.2), rotation=(math.pi / 2, 0, a))
        ob = bpy.context.object
        bm = bmesh.new()
        bm.from_mesh(ob.data)
        # torus local y is world up here (rotated 90 deg about x): keep the upper half only
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.y < 0.0], context="VERTS")
        bm.to_mesh(ob.data)
        bm.free()
        ob.scale = (1, 0.956, 1)
        ob.data.materials.append(rib)
        C.attach(ob, b.root)
    for i, (x, y) in enumerate(((-2.4, -3.4), (2.4, -3.4), (-3.8, -0.8))):
        b.box((x, y, 2.6), (0.9, 0.9, 0.9), b.m("glass", GLASS), glow=True).rotation_euler = (0.5, 0, math.atan2(y, x) + math.pi / 2)
    # porch
    prefab(b, 0, -5.4, 2.2, 1.8, 2.7, ALLOY, 3, seams=5.0)
    door(b, 0, -6.3)
    b.box((0, 0, 4.98), (0.8, 0.8, 0.25), b.m("unit", STEEL))
    return 5.2, 5.0


def k_shed(b):
    """Vehicle shed 10 x 7 x 4.5 m, open to the south."""
    wall = b.m("shedwall", DIRT, grad=(ALLOY2, 1.6))
    b.box((0, 3.3, 2.25), (10, 0.4, 4.5), wall)
    b.box((-4.8, 0, 2.25), (0.4, 7, 4.5), wall)
    b.box((4.8, 0, 2.25), (0.4, 7, 4.5), wall)
    b.box((0, 0, 4.65), (10.6, 7.6, 0.3), b.m("roof", GRAPHITE))
    b.box((0, 0, 0.03), (9.2, 6.6, 0.06), b.m("floor", (0.38, 0.36, 0.33)))
    # oil stain, bench, tool rack, a work lamp
    b.box((0.5, 0.4, 0.065), (2.2, 1.6, 0.01), b.m("stain", (0.25, 0.23, 0.21)))
    b.box((-3.6, 2.6, 0.45), (2.2, 0.8, 0.9), b.m("bench", STEEL))
    b.box((3.4, 2.9, 1.2), (2.0, 0.3, 2.0), b.m("rack", RUST))
    b.box((0, -3.45, 4.35), (8.8, 0.2, 0.3), b.m("beam", GRAPHITE))
    b.box((0, 2.2, 4.4), (1.4, 0.3, 0.1), b.m("lampglow", AMBER), glow=True)
    for i, x in enumerate((-2.2, 2.2)):
        b.box((x, 3.2, 1.6), (1.6, 0.05, 1.0), b.m("glass", GLASS), glow=True)
    return 4.8, 3.6


def k_tank(b):
    """Water / fuel tank, 2.2 m radius, 5 m tall, on a ring footing."""
    st = b.m("tank", (0.48, 0.46, 0.43), grad=(STEEL, 2.0))
    b.cyl((0, 0, 0.15), 2.45, 0.3, b.m("plinth", (0.30, 0.29, 0.27)), segs=24)
    b.cyl((0, 0, 2.6), 2.2, 4.6, st, segs=28)
    b.dome((0, 0, 4.9), 2.2, 0.45, st, segs=28)
    for z in (1.2, 2.6, 4.0):
        b.cyl((0, 0, z), 2.23, 0.12, b.m("band", GRAPHITE), segs=28)
    # ladder on the west side, a pipe and valve to the south
    for x0 in (-0.25, 0.25):
        b.line((-2.3, x0, 0.3), (-2.3, x0, 5.1), 0.03, b.m("ladder", GRAPHITE))
    for z in np.arange(0.6, 5.0, 0.4):
        b.line((-2.3, -0.25, z), (-2.3, 0.25, z), 0.02, b.m("ladder", GRAPHITE))
    b.line((0.6, -2.2, 0.5), (0.6, -3.0, 0.5), 0.12, b.m("pipe", STEEL))
    b.cyl((0.6, -3.05, 0.5), 0.2, 0.12, b.m("valve", RED), segs=10, axis="Y")
    b.box((0.0, -2.21, 3.3), (1.6, 0.04, 0.5), b.m("sign", OCHRE))
    return 5.4, 2.4


def k_mast(b):
    """Comms mast, 18 m lattice with a dish and a red beacon."""
    st = b.m("lattice", STEEL)
    b.box((0, 0, 0.2), (1.4, 1.4, 0.4), b.m("plinth", (0.30, 0.29, 0.27)))
    pts = [(-0.35, -0.35), (0.35, -0.35), (0.35, 0.35), (-0.35, 0.35)]
    for x, y in pts:
        b.line((x * 1.4, y * 1.4, 0.4), (x * 0.5, y * 0.5, 18.0), 0.05, st)
    for z in np.arange(1.4, 18.0, 1.6):
        k = 1.4 - (1.4 - 0.5) * (z / 18.0)
        for i in range(4):
            a = pts[i]
            c = pts[(i + 1) % 4]
            b.line((a[0] * k, a[1] * k, z), (c[0] * k, c[1] * k, z), 0.025, st)
    dish = b.m("dish", ALLOY)
    b.dome((0.0, -0.45, 14.0), 0.9, 0.3, dish).rotation_euler = (math.radians(75), 0, 0)
    b.line((0, -0.2, 14.0), (0, -0.6, 14.0), 0.05, st)
    b.box((0, 0, 18.1), (0.25, 0.25, 0.25), b.m("beacon", RED), glow=True)
    b.box((0.0, 0.0, 0.9), (0.6, 0.5, 1.0), b.m("cabinet", GRAPHITE))
    return 18.3, 0.8


def k_lamp(b):
    """Road lamp, 6 m mast with an arm over the road (to the south)."""
    st = b.m("pole", STEEL)
    b.cyl((0, 0, 0.15), 0.22, 0.3, b.m("plinth", (0.30, 0.29, 0.27)), segs=10)
    b.cyl((0, 0, 3.0), 0.09, 6.0, st, segs=10)
    b.line((0, 0, 5.9), (0, -1.0, 6.05), 0.05, st)
    b.box((0, -1.05, 6.0), (0.32, 0.7, 0.14), b.m("lamp_house", GRAPHITE))
    b.box((0, -1.1, 5.92), (0.24, 0.5, 0.04), b.m("lampglow", AMBER), glow=True)
    return 6.2, 0.25


def k_solar(b):
    """One solar table: 3 panels 6.4 x 2.3 m tilted 24 deg, on posts."""
    pan = b.m("panel", (0.18, 0.22, 0.32), back=(0.30, 0.36, 0.48))
    st = b.m("pole", STEEL)
    for i, x in enumerate((-7.0, 0.0, 7.0)):
        b.tilt_box((x, 0, 1.0), (6.4, 2.3, 0.08), pan, rx=math.radians(-24))
        for gx in (-2.6, 2.6):
            b.line((x + gx, -0.6, 0), (x + gx, -0.6, 0.6), 0.05, st)
            b.line((x + gx, 0.6, 0), (x + gx, 0.6, 1.4), 0.05, st)
        for gx in (-1.6, 0.0, 1.6):
            b.tilt_box((x + gx, -0.01, 1.05), (0.04, 2.3, 0.02), b.m("frame", STEEL), rx=math.radians(-24))
    return 1.6, 1.5


def k_crates(b):
    """Crate stack by the shed."""
    rng = random.Random(5)
    cols = [(0.55, 0.55, 0.48), (0.43, 0.44, 0.38), (0.62, 0.50, 0.32)]
    for i in range(4):
        x = -2.0 + i * 1.35
        m = b.m("crate%d" % (i % 3), cols[i % 3])
        b.box((x, 0, 0.625), (1.25, 1.25, 1.25), m)
        b.box((x, -0.63, 0.625), (1.27, 0.02, 0.12), b.m("strap", GRAPHITE))
        b.box((x, -0.63, 0.625), (0.12, 0.02, 1.27), b.m("strap", GRAPHITE))
        if rng.random() < 0.5:
            b.box((x + 0.1, 0.05, 1.25 + 0.4), (0.8, 0.8, 0.8), b.m("crate%d" % ((i + 1) % 3), cols[(i + 1) % 3]))
    return 2.1, 2.8


def k_hab(b):
    """Habitat module 12 x 9 m, one storey 4.2 m."""
    top = prefab(b, 0, 0, 12, 9, 4.2, ALLOY2, 11)
    door(b, -2.5, -4.5)
    for wx in (0.8, 3.6):
        window(b, wx, -4.5, 1.6)
    window(b, -6.0, 0.0, 1.6, face="W")
    roof_unit(b, 2.5, 2.0, top)
    vent(b, -3.5, 2.5, top)
    return 4.8, 5.0


def k_cabin(b):
    """Prefab cabin 12 x 9 m with a pitched roof and a porch."""
    wall = b.m("cabwall", DIRT, grad=(SAND, 1.4))
    b.box((0, 0, 1.6), (11.4, 8.4, 3.2), wall)
    b.box((0, 0, 0.15), (11.6, 8.6, 0.3), b.m("plinth", (0.30, 0.29, 0.27)))
    rf = b.m("roofc", RUST)
    for s in (-1, 1):
        b.tilt_box((0, s * 2.2, 3.95), (12.2, 4.9, 0.14), rf, rx=s * math.radians(-22))
    b.box((0, 0, 4.85), (12.3, 0.3, 0.14), b.m("ridge", GRAPHITE))
    cor = b.m("corr", tuple(x * 0.84 for x in RUST))
    for i in range(24):
        x = -5.9 + i * 0.51
        for s in (-1, 1):
            b.tilt_box((x, s * 2.2, 4.03), (0.05, 4.9, 0.02), cor, rx=s * math.radians(-22))
    # porch deck + posts
    b.box((-1.0, -5.0, 0.2), (5.0, 1.6, 0.12), b.m("deck", WOOD))
    for x in (-3.3, 1.3):
        b.cyl((x, -5.6, 1.5), 0.07, 2.6, b.m("post", WOOD), segs=6)
    b.tilt_box((-1.0, -5.0, 2.85), (5.2, 1.9, 0.08), rf, rx=math.radians(10))
    door(b, -1.0, -4.2, lamp=True, col=WOOD)
    window(b, 2.4, -4.2, 1.6, w=1.6)
    window(b, -4.0, -4.2, 1.6, w=1.0)
    window(b, -5.7, 1.0, 1.6, face="W")
    b.box((3.8, 2.0, 4.9), (0.5, 0.5, 1.4), b.m("chimney", (0.42, 0.40, 0.38)))
    return 5.6, 4.5


def k_conthome(b):
    """Container home: a 12 x 3 m shipping container on footings, door cut in, awning."""
    ct = b.m("cont", (0.46, 0.30, 0.22), grad=(RUST, 1.2))
    b.box((0, 0, 1.55), (12, 3.0, 2.6), ct)
    rib = b.m("crib", (0.40, 0.25, 0.18))
    for i in range(20):
        x = -5.8 + i * 0.61
        b.box((x, -1.52, 1.55), (0.12, 0.05, 2.5), rib)
    for x in (-5.6, 5.6):
        for y in (-1.2, 1.2):
            b.box((x, y, 0.12), (0.5, 0.5, 0.24), b.m("plinth", (0.30, 0.29, 0.27)))
    door(b, 1.5, -1.55, lamp=True)
    window(b, -2.5, -1.55, 1.9, w=1.8, h=0.8)
    b.tilt_box((-1.0, -2.6, 2.6), (6.0, 2.2, 0.06), b.m("tarp", CLOTH), rx=math.radians(8))
    for x in (-3.8, 1.8):
        b.cyl((x, -3.6, 1.2), 0.05, 2.4, b.m("post", STEEL), segs=6)
    b.cyl((3.5, 0.5, 3.1), 0.35, 0.3, b.m("unit", STEEL), segs=10)
    return 3.3, 6.2


def k_store(b):
    """Storage shed 15 x 9 m, big roller door."""
    top = prefab(b, 0, 0, 15, 9, 4.0, OCHRE, 21, seams=1.5)
    b.box((-2.5, -4.53, 1.6), (4.2, 0.06, 3.2), b.m("roller", STEEL))
    for z in np.arange(0.2, 3.2, 0.25):
        b.box((-2.5, -4.57, z), (4.1, 0.02, 0.04), b.m("rollerline", (0.42, 0.44, 0.46)))
    door(b, 3.5, -4.5)
    b.box((-2.5, -4.75, 3.45), (0.4, 0.3, 0.12), b.m("lamp_house", GRAPHITE))
    b.box((-2.5, -4.8, 3.38), (0.3, 0.2, 0.05), b.m("lampglow", AMBER), glow=True)
    b.box((5.5, -4.6, 3.3), (2.2, 0.08, 0.45), b.m("sign", RED))
    return 4.4, 5.0


def k_cantina(b):
    """Cantina 15 x 12 m: warm walls, wide windows, an awning over the door, a sign."""
    top = prefab(b, 0, 0, 15, 12, 4.5, (0.62, 0.42, 0.34), 31, seams=2.0)
    door(b, -2.0, -6.0, w=1.6)
    b.tilt_box((-2.0, -7.0, 2.8), (5.0, 2.2, 0.08), b.m("tarp", (0.55, 0.20, 0.16)), rx=math.radians(12))
    for x in (-4.0, 0.0):
        b.cyl((x, -7.9, 1.3), 0.06, 2.6, b.m("post", WOOD), segs=6)
    for wx in (2.6, 5.4):
        window(b, wx, -6.0, 1.7, w=2.2, h=1.3)
    window(b, -7.5, -2.0, 1.7, w=2.2, h=1.3, face="W")
    window(b, -7.5, 2.4, 1.7, w=2.2, h=1.3, face="W")
    b.box((0.5, -6.12, 4.0), (4.0, 0.1, 0.7), b.m("sign", OCHRE))
    b.box((0.5, -6.2, 4.0), (3.4, 0.04, 0.4), b.m("signglow", (0.95, 0.55, 0.25)), glow=True)
    roof_unit(b, 4.0, 3.0, top, 1.2)
    vent(b, -4.5, 3.5, top)
    b.cyl((-5.6, 4.6, top + 0.9), 0.25, 1.8, b.m("chimney", (0.42, 0.40, 0.38)), segs=10)
    # barrels and a bench out front
    for i, x in enumerate((5.8, 6.5)):
        b.cyl((x, -6.8, 0.5), 0.32, 1.0, b.m("barrel", RUST), segs=12)
    b.box((2.5, -7.0, 0.25), (2.0, 0.5, 0.5), b.m("bench", WOOD))
    return 5.4, 6.5


def k_power(b):
    """Generator / solar box 6 x 6 m: a fenced generator with exhaust and cable drum."""
    b.box((0, 0, 0.1), (6, 6, 0.2), b.m("slab", (0.40, 0.39, 0.36)))
    b.box((0, 0.6, 1.0), (3.6, 2.0, 1.6), b.m("gen", (0.72, 0.60, 0.22), grad=(0.80, 0.68, 0.28) and None))
    b.box((0, 0.6, 1.85), (3.7, 2.1, 0.1), b.m("roof", GRAPHITE))
    b.cyl((1.3, 1.2, 2.6), 0.15, 1.6, b.m("pipe", STEEL), segs=8)
    for i in range(6):
        b.box((-1.5 + i * 0.6, -0.42, 1.0), (0.4, 0.04, 0.9), b.m("grille", GRAPHITE))
    b.box((-1.9, -0.42, 1.5), (0.2, 0.05, 0.2), b.m("led", (0.4, 0.95, 0.4)), glow=True)
    fence = b.m("fence", STEEL)
    for x, y, x2, y2 in ((-2.9, -2.9, 2.9, -2.9), (-2.9, -2.9, -2.9, 2.9), (2.9, -2.9, 2.9, 2.9), (-2.9, 2.9, 2.9, 2.9)):
        b.line((x, y, 1.2), (x2, y2, 1.2), 0.03, fence)
        b.line((x, y, 0.4), (x2, y2, 0.4), 0.03, fence)
    for x in (-2.9, 0, 2.9):
        for y in (-2.9, 2.9):
            b.cyl((x, y, 0.65), 0.05, 1.3, fence, segs=6)
    return 2.0, 3.0


def k_tower(b):
    """Watchtower: 8 m on four legs, a hut on top with a searchlight."""
    st = b.m("lattice", STEEL)
    for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
        b.line((x * 1.4, y * 1.4, 0), (x * 1.0, y * 1.0, 6.0), 0.08, st)
    for z in (2.0, 4.0):
        k = 1.4 - 0.4 * z / 6
        for a, c in (((-1, -1), (1, -1)), ((1, -1), (1, 1)), ((1, 1), (-1, 1)), ((-1, 1), (-1, -1))):
            b.line((a[0] * k, a[1] * k, z), (c[0] * k, c[1] * k, z), 0.04, st)
    b.box((0, 0, 6.1), (2.8, 2.8, 0.2), b.m("deck", GRAPHITE))
    before = set(b.root.children)
    prefab(b, 0, 0, 2.2, 2.2, 1.8, ALLOY2, 41, seams=5.0, plinth=False)
    for ob in list(b.root.children):
        if ob not in before:
            ob.location.z += 6.2
    window(b, 0, -1.1, 7.4, w=1.6, h=0.6)
    window(b, -1.1, 0, 7.4, w=1.6, h=0.6, face="W")
    b.line((0, -1.4, 0.2), (0, -1.4, 6.0), 0.03, b.m("ladder", GRAPHITE))
    b.box((0.9, -1.2, 8.3), (0.3, 0.4, 0.25), b.m("lampglow", AMBER), glow=True)
    return 9.2, 1.6


def k_cond(b):
    """Moisture condenser: a 3.2 m finned column with a tank at its foot."""
    st = b.m("cond", (0.62, 0.66, 0.70))
    b.cyl((0, 0, 0.1), 0.9, 0.2, b.m("plinth", (0.30, 0.29, 0.27)), segs=16)
    b.cyl((0, 0, 1.7), 0.35, 3.0, st, segs=16)
    for z in np.arange(0.8, 3.0, 0.35):
        b.cyl((0, 0, z), 0.62, 0.05, b.m("fin", ALLOY), segs=16)
    b.dome((0, 0, 3.2), 0.4, 0.3, st, segs=16)
    b.cyl((0.75, -0.3, 0.45), 0.35, 0.7, b.m("drum", SLATE), segs=12)
    b.box((-0.36, 0, 1.4), (0.05, 0.12, 0.12), b.m("led", (0.4, 0.8, 0.95)), glow=True)
    return 3.5, 0.9


KINDS = {
    "town_office": (k_office, ["building", "enter"], 12, 6),
    "town_dome": (k_dome, ["building", "enter"], 10, 11),
    "town_shed": (k_shed, ["building", "enter", "cover"], 10, 7),
    "town_tank": (k_tank, ["climb", "cover"], 4.4, 4.4),
    "town_mast": (k_mast, ["landmark"], 1.4, 1.4),
    "town_lamp": (k_lamp, ["light"], 0.4, 0.4),
    "town_solar": (k_solar, ["power"], 21, 2.4),
    "town_crates": (k_crates, ["cover", "loot"], 5.4, 1.3),
    "town_hab": (k_hab, ["building", "enter"], 12, 9),
    "town_cabin": (k_cabin, ["building", "enter"], 12, 9),
    "town_conthome": (k_conthome, ["building", "enter"], 12, 3),
    "town_store": (k_store, ["building", "enter"], 15, 9),
    "town_cantina": (k_cantina, ["building", "enter"], 15, 12),
    "town_power": (k_power, ["power"], 6, 6),
    "town_tower": (k_tower, ["climb", "landmark"], 3, 3),
    "town_cond": (k_cond, ["water"], 1.8, 1.8),
}


# ------------------------------------------------------------------ camera and passes
def corner_camera(cw, ch, anchor_px):
    cam_d = bpy.data.cameras.new("cam")
    cam_d.type = "ORTHO"
    cam = bpy.data.objects.new("cam", cam_d)
    bpy.context.scene.collection.objects.link(cam)
    cam.rotation_euler = (math.radians(90.0 - PITCH), 0, math.radians(-45.0))
    bpy.context.view_layer.update()
    rot = cam.matrix_world.to_3x3()
    up = rot @ Vector((0, 1, 0))
    view = rot @ Vector((0, 0, -1))
    target = up * ((ch / 2.0 - anchor_px) * MPP)
    cam.location = target - view * 80.0
    cam_d.ortho_scale = max(cw, ch) * MPP
    cam_d.clip_end = 200
    sc = bpy.context.scene
    sc.camera = cam
    sc.render.resolution_x = cw * SS
    sc.render.resolution_y = ch * SS
    return cam


def top_camera(n):
    cam_d = bpy.data.cameras.new("top")
    cam_d.type = "ORTHO"
    cam = bpy.data.objects.new("top", cam_d)
    bpy.context.scene.collection.objects.link(cam)
    cam.location = (0, 0, 60)
    cam_d.ortho_scale = n * TOP_MPP
    cam_d.clip_end = 200
    sc = bpy.context.scene
    sc.camera = cam
    sc.render.resolution_x = n
    sc.render.resolution_y = n
    return cam


def swap_pass(b, glow_on):
    """Glow pass: lit windows white, everything else black (keeps occlusion)."""
    blk = bpy.data.materials.get("_black") or C.mat("_black", (0, 0, 0))
    wht = bpy.data.materials.get("_white") or C.mat("_white", (1, 1, 1))
    saved = {}
    for ob in b.root.children_recursive:
        if ob.type != "MESH":
            continue
        saved[ob.name] = [s.material for s in ob.material_slots]
        for s in ob.material_slots:
            s.material = wht if (glow_on and ob in b.glow) else blk
    return saved


def ao_material():
    m = bpy.data.materials.get("_ao")
    if m:
        return m
    m = bpy.data.materials.new("_ao")
    m.use_nodes = True
    nt = m.node_tree
    for n in list(nt.nodes):
        nt.nodes.remove(n)
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    ao = nt.nodes.new("ShaderNodeAmbientOcclusion")
    ao.samples = 16
    ao.inputs["Distance"].default_value = 1.6
    em = nt.nodes.new("ShaderNodeEmission")
    nt.links.new(ao.outputs["AO"], em.inputs["Color"])
    nt.links.new(em.outputs[0], out.inputs["Surface"])
    return m


def ao_pass(b, sc, tmp, ground=True):
    """Ambient occlusion (corners, eaves, wall feet against the ground): 1 open, 0 closed. A ground plane is there
    only for this pass, so walls darken where they meet the land."""
    aom = ao_material()
    saved = {}
    for ob in b.root.children_recursive:
        if ob.type == "MESH":
            saved[ob.name] = [s.material for s in ob.material_slots]
            for s in ob.material_slots:
                s.material = aom
    gp = None
    if ground:
        bpy.ops.mesh.primitive_plane_add(size=80, location=(0, 0, -0.001))
        gp = bpy.context.object
        gp.visible_camera = False
    sc.cycles.samples = 24
    sc.render.filepath = tmp
    bpy.ops.render.render(write_still=True)
    sc.cycles.samples = 6
    r = C.read_exr(tmp)
    if gp:
        bpy.data.objects.remove(gp, do_unlink=True)
    restore(saved)
    return r


def restore(saved):
    for name, ms in saved.items():
        ob = bpy.data.objects[name]
        for s, m in zip(ob.material_slots, ms):
            s.material = m


def build_one(name, sc, tmp):
    fn, mech, fw, fd = KINDS[name]
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob, do_unlink=True)
    C.MATS.clear()
    for m in list(bpy.data.materials):
        bpy.data.materials.remove(m)
    C.HGT[0] = RANGE
    b = B()
    h, r = fn(b)
    bpy.context.view_layer.update()
    # cell: room for the footprint diagonal and the height
    span = (fw + fd) * 0.7071 + 4.0
    cw = int(math.ceil(span / MPP))
    ch = int(math.ceil((h * math.cos(math.radians(PITCH)) + (fw + fd) * 0.7071 * math.sin(math.radians(PITCH)) + 4.0) / MPP))
    anchor_px = int(math.ceil(((fw + fd) * 0.3536 * math.sin(math.radians(PITCH)) + 2.0) / MPP))
    corner_camera(cw, ch, anchor_px)
    a, col, nv, hh = C.render_frame(sc, tmp)
    saved = swap_pass(b, True)
    C.set_mode(0)
    sc.render.filepath = tmp
    bpy.ops.render.render(write_still=True)
    g = C.read_exr(tmp)
    restore(saved)
    glow = g[..., 0] / np.maximum(a, 1e-6)
    aor = ao_pass(b, sc, tmp)
    ao = aor[..., 0] / np.maximum(a, 1e-6)
    col = col * (0.45 + 0.55 * np.clip(ao, 0, 1))[..., None] ** 1.0
    ac = a.reshape(ch, SS, cw, SS).mean(axis=(1, 3))
    cc = C.lin_to_srgb(C.box(col, a))
    nn = C.box(nv, a)
    hb = C.box(hh, a)
    gl = np.clip(C.box(glow, a), 0, 1)
    on = ac >= 0.45
    ys, xs = np.nonzero(on)
    y0, y1, x0, x1 = int(ys.min()), int(ys.max()) + 1, int(xs.min()), int(xs.max()) + 1
    rgba = np.zeros((ch, cw, 4), np.uint8)
    rgba[..., :3] = (cc * 255 + 0.5).astype(np.uint8)
    rgba[..., 3] = np.where(on, 255, 0)
    nl = nn[..., :2] / np.maximum(np.linalg.norm(nn, axis=2, keepdims=True)[..., :1], 1e-6)
    nh = np.zeros((ch, cw, 4), np.uint8)
    nh[..., 0] = np.clip((nl[..., 0] * 0.5 + 0.5) * 255 + 0.5, 0, 255)
    nh[..., 1] = np.clip((nl[..., 1] * 0.5 + 0.5) * 255 + 0.5, 0, 255)
    nh[..., 2] = np.clip(hb * 255 + 0.5, 0, 255)
    nh[..., 3] = np.clip(255 - gl * 255 + 0.5, 0, 255)
    edge = int(on[0].sum() + on[:, 0].sum() + on[:, -1].sum() + on[-1].sum())
    # straight-down heights for the shadow card
    n = int(math.ceil((max(fw, fd) + 3.0) / TOP_MPP / 4.0)) * 4
    top_camera(n)
    C.set_mode(2)
    sc.render.filepath = tmp
    sc.render.resolution_x = n * 2
    sc.render.resolution_y = n * 2
    bpy.ops.render.render(write_still=True)
    t = C.read_exr(tmp)
    ta = t[..., 3]
    th = t[..., 0] / np.maximum(ta, 1e-6)
    ta = ta.reshape(n, 2, n, 2).mean(axis=(1, 3))
    th = th.reshape(n, 2, n, 2).max(axis=(1, 3))
    hbimg = np.zeros((n, n, 4), np.uint8)
    hbimg[..., 0] = np.clip(th * 255 + 0.5, 0, 255)
    hbimg[..., 3] = np.where(ta > 0.4, 255, 0)
    hbimg = hbimg[::-1]       # EXR rows run bottom-up here? keep north (+Y) at the top: checked below
    return {"name": name, "col": rgba[y0:y1, x0:x1], "nh": nh[y0:y1, x0:x1],
            "anchor": [cw / 2.0 - x0, ch - anchor_px - y0], "h": h, "r": r, "mech": mech, "edge": edge,
            "top": hbimg, "top_n": n, "fw": fw, "fd": fd}


def pack(cells, out):
    # shelf packing into a power-of-two atlas, widest first
    cells = sorted(cells, key=lambda c: -c["col"].shape[0])
    W = 2048
    x = y = rowh = 0
    pos = {}
    for c in cells:
        h, w = c["col"].shape[:2]
        if x + w > W:
            x = 0
            y += rowh + 2
            rowh = 0
        pos[c["name"]] = (x, y)
        x += w + 2
        rowh = max(rowh, h)
    H = 1
    while H < y + rowh:
        H *= 2
    col_img = np.zeros((H, W, 4), np.uint8)
    nh_img = np.zeros((H, W, 4), np.uint8)
    nh_img[..., 3] = 255
    os.makedirs(os.path.join(out, "top"), exist_ok=True)
    pieces = {}
    for c in cells:
        h, w = c["col"].shape[:2]
        px, py = pos[c["name"]]
        col_img[py:py + h, px:px + w] = c["col"]
        nh_img[py:py + h, px:px + w] = c["nh"]
        Image.fromarray(c["top"]).save(os.path.join(out, "top", c["name"] + "_hb.png"))
        pieces[c["name"]] = {
            "kind": "building" if "building" in c["mech"] else "prop", "biomes": ["any"], "tech": "frontier", "wear": "worn",
            "mechanics": c["mech"], "sway": 0.0, "size_m": [round(w * MPP, 2), round(h * MPP, 2)], "height_m": RANGE,
            "real_height_m": round(c["h"], 2), "footprint_r": c["r"], "footprint_m": [c["fw"], c["fd"]],
            "tint_slots": ["faction"], "states": {}, "m_per_px": MPP, "glow": True,
            "anchor": [round(float(c["anchor"][0]), 1), round(float(c["anchor"][1]), 1)],
            "top": {"img": "res://pixel/town/top/%s_hb.png" % c["name"], "range": RANGE,
                    "size": [c["top_n"] * TOP_MPP, c["top_n"] * TOP_MPP]},
            "source": "blender 5.3.1: blender/pixel_town/town.py", "atlas": "town", "rect": [px, py, w, h]}
    Image.fromarray(col_img).save(os.path.join(out, "town_col.png"))
    Image.fromarray(nh_img).save(os.path.join(out, "town_nh.png"))
    lib = {"version": 1, "m_per_px": MPP,
           "atlases": {"town": {"col": "res://pixel/town/town_col.png", "nh": "res://pixel/town/town_nh.png", "size": [W, H]}},
           "pieces": pieces}
    with open(os.path.join(out, "town_pieces.json"), "w") as fh:
        json.dump(lib, fh, indent=1)
    print("atlas", W, "x", H)


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else "/tmp/town"
    only = sys.argv[2].split(",") if len(sys.argv) > 2 else list(KINDS)
    os.makedirs(out, exist_ok=True)
    C.SS = SS
    sc = C.reset()
    tmp = "/tmp/town_frame.exr"
    cells = []
    for name in only:
        c = build_one(name, sc, tmp)
        print(name, c["col"].shape[1], "x", c["col"].shape[0], "edge", c["edge"])
        cells.append(c)
        Image.fromarray(c["col"]).save(os.path.join(out, "_prev_" + name + ".png"))
    pack(cells, out)


if __name__ == "__main__":
    main()
