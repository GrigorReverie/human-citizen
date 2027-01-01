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
try:
    from PIL import Image
except ImportError:      # the PC's Blender: it writes --cells (numpy), the cloud packs them
    Image = None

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
        self.blocks = []        # cutaway furniture footprints (local x0, y0, x1, y1)
        self.lamps = []         # cutaway indoor lamps (local x, y, z, strength)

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

def _atlas_bleed():
    """tools/atlas_bleed.py: copy sprite edges out into the clear area (no bright rims under linear filtering)"""
    import importlib.util
    p = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "godot-game", "game", "tools", "atlas_bleed.py")
    sp = importlib.util.spec_from_file_location("atlas_bleed", p)
    m = importlib.util.module_from_spec(sp)
    sp.loader.exec_module(m)
    return m.bleed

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



# ------------------------------------------------------------------ walk-in cutaways (phase 2 round 4)
# A building's "_cut" picture is the same building with its roof gone and its camera-side walls (south + west) cut
# down to STUB, the back walls (north + east) left standing to "back" m, the room furnished. The game swaps to it
# with a dither when the captain walks in. Furniture footprints (blocks), lamps and people spots go to the JSON.
STUB = 0.8
FLOOR_WOOD = (0.46, 0.34, 0.24)
FLOOR_METAL = (0.40, 0.41, 0.42)
RUG = (0.55, 0.24, 0.18)


def _cutter(x0, y0, z0, x1, y1, z1):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2))
    ob = bpy.context.object
    ob.scale = (x1 - x0, y1 - y0, z1 - z0)
    ob.hide_render = True
    return ob


def cut_building(b, spec):
    """Hollow the walls (interior air), take away the roof and the camera-side walls above STUB."""
    x0, y0, x1, y1 = spec["inner"]
    zf = spec["floor"]
    back = spec["back"]
    if spec.get("round"):
        cutters = [
            _dome_cutter(spec["round"], spec.get("dome_h", 4.6), 0.2),   # round room air (follows the shell in)
            _half_cutter(0.0, STUB),                             # camera half above the stub (keeps the NE curve)
            _cutter(-60.0, -60.0, back, 60.0, 60.0, 60.0),
        ]
    else:
        cutters = [
            _cutter(x0, y0, zf, x1, y1, 60.0),                   # the room's air (solid wall boxes are filled)
            _cutter(-60.0, -60.0, STUB, x1, y1, 60.0),           # camera side above the stub (keeps N + E walls)
            _cutter(-60.0, -60.0, back, 60.0, 60.0, 60.0),       # roof and anything above the back walls
        ]
    for dx, gw in spec["doors"]:                                 # doorways open (the door leaf is cut away too)
        cutters.append(_cutter(dx - gw / 2, -60.0, 0.28, dx + gw / 2, y0 + 0.01, 60.0))
    obs = [ob for ob in b.root.children_recursive if ob.type == "MESH"]
    for ob in obs:
        for i, c in enumerate(cutters):
            md = ob.modifiers.new("cut%d" % i, "BOOLEAN")
            md.operation = "DIFFERENCE"
            md.object = c
            md.solver = "EXACT"
            md.use_hole_tolerant = bool(spec.get("round"))       # open shells (the dome, its ribs) cut cleanly
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    for ob in obs:
        me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
        ob.modifiers.clear()
        old = ob.data
        ob.data = me
        if old.users == 0:
            bpy.data.meshes.remove(old)
        if len(me.polygons) == 0:
            if ob in b.glow:
                b.glow.remove(ob)
            bpy.data.objects.remove(ob, do_unlink=True)
    for c in cutters:
        bpy.data.objects.remove(c, do_unlink=True)


def floor(b, spec, rgb, planks=0.0):
    x0, y0, x1, y1 = spec["inner"]
    zf = spec["floor"]
    b.box(((x0 + x1) / 2, (y0 + y1) / 2, zf - 0.01), (x1 - x0, y1 - y0, 0.04), b.m("floor", rgb))   # top 1 cm above the wall-box remnant
    if planks > 0:
        # worn boards / panels as a few soft patches (regular lines would shimmer as moire at 6 cm a pixel)
        rng = random.Random(int((x1 - x0) * 100 + (y1 - y0) * 7))
        for i in range(int((x1 - x0) * (y1 - y0) / 6) + 2):
            w = rng.uniform(0.8, 2.6)
            d = rng.uniform(0.6, 1.8)
            px = rng.uniform(x0 + w / 2, x1 - w / 2)
            py = rng.uniform(y0 + d / 2, y1 - d / 2)
            k = rng.choice((0.9, 0.94, 1.06, 1.1))
            b.box((px, py, zf + 0.012 + i * 0.0002), (w, d, 0.004), b.m("patch%.2f%s" % (k, str(rgb)), tuple(min(1, c * k) for c in rgb)))
    # skirting shadow line where the floor meets the back walls
    b.box(((x0 + x1) / 2, y1 - 0.04, zf + 0.06), (x1 - x0, 0.06, 0.12), b.m("skirt", GRAPHITE))
    b.box((x1 - 0.04, (y0 + y1) / 2, zf + 0.06), (0.06, y1 - y0, 0.12), b.m("skirt", GRAPHITE))


def block(b, x0, y0, x1, y1):
    b.blocks.append([round(x0, 2), round(y0, 2), round(x1, 2), round(y1, 2)])


def table_round(b, x, y, zf, r=0.5, h=0.76):
    b.cyl((x, y, zf + h - 0.03), r, 0.05, b.m("tabletop", WOOD), segs=16)
    b.cyl((x, y, zf + h / 2), 0.05, h, b.m("tleg", GRAPHITE), segs=6)
    b.cyl((x, y, zf + 0.02), 0.28, 0.04, b.m("tleg", GRAPHITE), segs=10)
    block(b, x - r, y - r, x + r, y + r)


def stool(b, x, y, zf, h=0.48, r=0.18):
    b.cyl((x, y, zf + h), r, 0.06, b.m("seat", (0.36, 0.22, 0.16)), segs=10)
    b.cyl((x, y, zf + h / 2), 0.035, h, b.m("tleg", GRAPHITE), segs=6)


def chair(b, x, y, zf, face):
    """face: direction the sitter looks, in radians from east (0) counter-clockwise."""
    dx, dy = math.cos(face), math.sin(face)
    b.box((x, y, zf + 0.45), (0.44, 0.44, 0.05), b.m("seat", (0.36, 0.22, 0.16)), rot=face)
    b.box((x - dx * 0.2, y - dy * 0.2, zf + 0.72), (0.06 if abs(dx) > 0.5 else 0.44, 0.44 if abs(dx) > 0.5 else 0.06, 0.5),
          b.m("seat", (0.36, 0.22, 0.16)))
    for sx in (-0.18, 0.18):
        for sy in (-0.18, 0.18):
            b.box((x + sx, y + sy, zf + 0.22), (0.04, 0.04, 0.44), b.m("tleg", GRAPHITE))


def shelf(b, x, y, zf, w, h, face, items=0, seed=0, deep=0.4):
    """A shelf unit against a back wall. face 'S' (on the north wall) or 'W' (on the east wall)."""
    rng = random.Random(seed)
    fr = b.m("shelf", (0.34, 0.33, 0.31))
    cols = [RUST, OCHRE, SLATE, (0.30, 0.42, 0.30), CLOTH, (0.62, 0.60, 0.55), RED]
    n = max(2, int(h / 0.5))
    for i in range(n + 1):
        z = zf + 0.08 + i * (h - 0.1) / n
        if face == "S":
            b.box((x, y, z), (w, deep, 0.035), fr)
        else:
            b.box((x, y, z), (deep, w, 0.035), fr)
        if i < n and items:
            k = 0.0
            while k < w - 0.15:
                s = rng.uniform(0.12, 0.34)
                ih = rng.uniform(0.12, min(0.38, (h - 0.1) / n - 0.06))
                if rng.random() < 0.8:
                    m = b.m("item%d" % rng.randrange(len(cols)), cols[rng.randrange(len(cols))])
                    o = -w / 2 + k + s / 2
                    if face == "S":
                        b.box((x + o, y + rng.uniform(-0.05, 0.05), z + ih / 2 + 0.02), (s * 0.9, deep * 0.7, ih), m)
                    else:
                        b.box((x + rng.uniform(-0.05, 0.05), y + o, z + ih / 2 + 0.02), (deep * 0.7, s * 0.9, ih), m)
                k += s + 0.04
    for o in (-w / 2, w / 2):
        if face == "S":
            b.box((x + o, y, zf + h / 2), (0.04, deep, h), fr)
        else:
            b.box((x, y + o, zf + h / 2), (deep, 0.04, h), fr)
    if face == "S":
        block(b, x - w / 2, y - deep / 2, x + w / 2, y + deep / 2)
    else:
        block(b, x - deep / 2, y - w / 2, x + deep / 2, y + w / 2)


def wall_lamp(b, x, y, z, face, col=AMBER):
    if face == "S":
        b.box((x, y - 0.06, z), (0.34, 0.12, 0.22), b.m("lamp_house", GRAPHITE))
        b.box((x, y - 0.13, z - 0.02), (0.26, 0.04, 0.14), b.m("lampglow", col), glow=True)
    else:
        b.box((x - 0.06, y, z), (0.12, 0.34, 0.22), b.m("lamp_house", GRAPHITE))
        b.box((x - 0.13, y, z - 0.02), (0.04, 0.26, 0.14), b.m("lampglow", col), glow=True)
    b.lamps.append([round(x, 2), round(y - (0.6 if face == "S" else 0), 2) if face == "S" else round(y, 2),
                    round(z, 2), 1.0])
    if face == "W":
        b.lamps[-1][0] = round(x - 0.6, 2)


def crate(b, x, y, zf, s=0.8, h=None, col=OCHRE, rot=0.0):
    h = h or s
    b.box((x, y, zf + h / 2), (s, s, h), b.m("crate%s" % str(col), col), rot=rot)
    b.box((x, y, zf + h + 0.005), (s * 0.9, s * 0.15, 0.01), b.m("strap", GRAPHITE), rot=rot)
    block(b, x - s / 2, y - s / 2, x + s / 2, y + s / 2)


def rug(b, x, y, zf, w, d, col=RUG):
    b.box((x, y, zf + 0.01), (w, d, 0.02), b.m("rug%s" % str(col), col))
    b.box((x, y, zf + 0.022), (w - 0.3, d - 0.3, 0.004), b.m("rugin%s" % str(col), tuple(c * 0.8 for c in col)))


def poster(b, x, y, z, w, h, col, face="S"):
    if face == "S":
        b.box((x, y - 0.02, z), (w, 0.02, h), b.m("poster%s" % str(col), col))
    else:
        b.box((x - 0.02, y, z), (0.02, w, h), b.m("poster%s" % str(col), col))


def in_cantina(b, s):
    """Halden's cantina: a bar along the north wall, bottles behind it, round tables, a stove in the corner."""
    zf = s["floor"]
    floor(b, s, FLOOR_WOOD, planks=0.6)
    rug(b, -4.2, -0.5, zf, 4.0, 5.0)
    # the bar: counter, foot rail, stools, back shelves of bottles under a neon sign
    bar = b.m("bar", (0.42, 0.28, 0.18))
    b.box((2.6, 3.6, zf + 0.53), (7.0, 0.7, 1.06), bar)
    b.box((2.6, 3.6, zf + 1.08), (7.2, 0.82, 0.06), b.m("bartop", (0.30, 0.20, 0.14)))
    b.box((2.6, 3.15, zf + 0.2), (7.0, 0.05, 0.05), b.m("rail", (0.70, 0.56, 0.32)))
    b.box((-0.85, 4.65, zf + 0.53), (0.1, 1.4, 1.06), bar)
    block(b, -0.9, 3.25, 6.1, 3.95)
    block(b, -0.95, 3.25, -0.75, 5.8)
    for i in range(6):
        stool(b, 0.0 + i * 1.15, 2.85, zf, h=0.72, r=0.19)
    shelf(b, 2.6, 5.55, zf, 6.0, 2.0, "S", items=0, deep=0.3)
    rng = random.Random(5)
    glassm = [b.m("bottle%d" % i, c) for i, c in enumerate([(0.30, 0.48, 0.32), (0.55, 0.36, 0.16), (0.62, 0.60, 0.50), (0.40, 0.20, 0.18)])]
    for row in range(3):
        z = zf + 0.12 + row * (1.9 / 4) + 0.02
        x = -0.3
        while x < 5.5:
            hh = rng.uniform(0.22, 0.34)
            b.cyl((x, 5.55, z + hh / 2), 0.05, hh, glassm[rng.randrange(4)], segs=6)
            x += rng.uniform(0.12, 0.2)
    b.box((2.6, 5.66, zf + 3.0), (3.4, 0.06, 0.55), b.m("neonback", GRAPHITE))
    b.box((2.6, 5.62, zf + 3.0), (3.0, 0.04, 0.3), b.m("neon", (0.95, 0.38, 0.30)), glow=True)
    # kegs and crates behind the bar's east end, a back door
    for i in range(3):
        b.cyl((6.6, 1.0 + i * 0.75, zf + 0.42), 0.32, 0.84, b.m("keg", (0.60, 0.58, 0.54)), segs=12)
    block(b, 6.25, 0.65, 7.3, 2.85)
    crate(b, 6.8, -1.4, zf, 0.8)
    crate(b, 6.8, -1.4, zf + 0.8, 0.7, col=RUST, rot=0.2)
    # tables: two by the windows (west), two by the door, a long card table in the middle
    for (tx, ty) in ((-5.2, -3.2), (-5.2, 1.6), (2.0, -3.6), (5.0, -2.4)):
        table_round(b, tx, ty, zf)
        for k in range(3):
            a = k * 2.1 + tx
            stool(b, tx + math.cos(a) * 0.85, ty + math.sin(a) * 0.85, zf)
        b.cyl((tx + 0.15, ty, zf + 0.85), 0.04, 0.12, glassm[0], segs=6)
    b.box((-1.6, 0.8, zf + 0.74), (2.4, 1.1, 0.06), b.m("tabletop", WOOD))
    for sx in (-1.0, 1.0):
        b.box((-1.6 + sx, 0.8, zf + 0.37), (0.08, 0.9, 0.72), b.m("tleg", GRAPHITE))
    block(b, -2.8, 0.25, -0.4, 1.35)
    for cx in (-2.3, -1.6, -0.9):
        chair(b, cx, 1.7, zf, -math.pi / 2)
        chair(b, cx, -0.1, zf, math.pi / 2)
    b.box((-1.9, 0.8, zf + 0.78), (0.5, 0.3, 0.02), b.m("cards", (0.85, 0.82, 0.74)))
    # a stove under the chimney (north-west), glowing
    b.box((-5.6, 4.9, zf + 0.5), (1.0, 0.8, 1.0), b.m("stove", (0.20, 0.20, 0.21)))
    b.box((-5.6, 4.48, zf + 0.45), (0.5, 0.04, 0.34), b.m("fire", (1.0, 0.55, 0.20)), glow=True)
    b.cyl((-5.6, 4.9, zf + 2.6), 0.16, 3.2, b.m("pipe", STEEL), segs=8)
    block(b, -6.1, 4.5, -5.1, 5.3)
    b.lamps.append([-5.6, 4.0, zf + 0.6, 0.8])
    # a music box on the east wall, wall lamps, posters
    b.box((7.05, -3.6, zf + 0.8), (0.4, 0.9, 1.6), b.m("juke", (0.40, 0.18, 0.14)))
    b.box((6.83, -3.6, zf + 1.1), (0.04, 0.6, 0.5), b.m("jukeglow", (0.95, 0.70, 0.35)), glow=True)
    block(b, 6.85, -4.05, 7.3, -3.15)
    for lx in (-4.5, -1.2, 5.6):
        wall_lamp(b, lx, 5.78, zf + 2.4, "S")
    for ly in (-3.0, 0.5):
        wall_lamp(b, 7.28, ly, zf + 2.4, "W")
    poster(b, -3.0, 5.79, zf + 2.0, 0.8, 1.1, (0.70, 0.60, 0.42))
    poster(b, 7.29, -1.0, zf + 1.9, 0.9, 0.7, (0.34, 0.40, 0.46), face="W")
    s["spots"] = [["bar", 2.6, 4.6, -90], ["stool", 1.15, 2.85, 90], ["stool", 3.45, 2.85, 90], ["table", -5.2, -2.35, 90],
                  ["cards", -1.6, -0.1, 90]]


def in_office(b, s):
    """The cargo office's ground floor: a counter facing the door, desks, shelves of parcels, the job board and the
    stair up to the first floor along the north wall."""
    zf = s["floor"]
    floor(b, s, FLOOR_METAL, planks=0.6)
    rug(b, -3.4, -1.6, zf, 2.0, 1.4, col=(0.32, 0.36, 0.40))
    ctr = b.m("counter", (0.50, 0.50, 0.48))
    b.box((0.6, -0.4, zf + 0.55), (3.6, 0.6, 1.1), ctr)
    b.box((0.6, -0.4, zf + 1.12), (3.8, 0.72, 0.05), b.m("ctrtop", (0.30, 0.31, 0.32)))
    b.box((0.0, -0.35, zf + 1.3), (0.5, 0.06, 0.36), b.m("screen", (0.25, 0.55, 0.62)), glow=True)
    block(b, -1.2, -0.76, 2.4, -0.04)
    # stair along the north wall rising east to the first floor (3 m)
    st = b.m("stair", (0.44, 0.44, 0.43))
    n = 14
    for i in range(n):
        x = -1.0 + i * 0.28
        h = (i + 1) * 3.0 / n
        b.box((x, 2.45, zf + h / 2), (0.28, 1.0, h), st)
    b.box((-1.0 + n * 0.14, 1.93, zf + 1.6), (n * 0.28, 0.05, 0.05), b.m("rail", (0.70, 0.56, 0.32)))
    block(b, -1.15, 1.9, -1.0 + n * 0.28, 2.95)
    # desks on the east side with terminals and chairs
    for dy in (-1.4, 1.0):
        b.box((4.6, dy, zf + 0.74), (1.6, 0.8, 0.05), b.m("desk", (0.36, 0.36, 0.36)))
        for sx in (-0.7, 0.7):
            b.box((4.6 + sx, dy, zf + 0.37), (0.05, 0.7, 0.72), b.m("tleg", GRAPHITE))
        b.box((5.1, dy + 0.1, zf + 1.0), (0.05, 0.5, 0.36), b.m("screen", (0.25, 0.55, 0.62)), glow=True)
        chair(b, 3.7, dy, zf, 0.0)
        block(b, 3.8, dy - 0.4, 5.4, dy + 0.4)
    # parcel shelves on the east wall, crates waiting by the door, the job board by the stair
    shelf(b, 5.65, -0.2, zf, 1.0, 2.4, "W", items=1, seed=3, deep=0.5)
    shelf(b, 3.9, 2.65, zf, 2.0, 2.2, "S", items=1, seed=4, deep=0.5)
    crate(b, -5.0, -2.0, zf, 0.9)
    crate(b, -4.9, -1.0, zf, 0.8, col=RUST, rot=0.3)
    crate(b, -5.0, -2.0, zf + 0.9, 0.6, col=SLATE)
    b.box((-3.2, 2.88, zf + 1.7), (1.6, 0.04, 1.0), b.m("board", (0.42, 0.36, 0.28)))
    for i in range(5):
        b.box((-3.8 + i * 0.3, 2.85, zf + 1.6 + (i % 2) * 0.3), (0.2, 0.02, 0.26), b.m("note", (0.88, 0.84, 0.72)))
    b.box((-3.2, 2.86, zf + 2.3), (1.0, 0.03, 0.12), b.m("boardglow", (0.98, 0.70, 0.32)), glow=True)
    b.cyl((-5.4, 2.5, zf + 0.6), 0.2, 1.2, b.m("cooler", (0.55, 0.62, 0.68)), segs=10)
    block(b, -5.65, 2.25, -5.15, 2.75)
    wall_lamp(b, -4.8, 2.92, zf + 2.4, "S")
    wall_lamp(b, 5.92, 1.9, zf + 2.3, "W")
    wall_lamp(b, 5.92, -2.0, zf + 2.3, "W")
    s["spots"] = [["clerk", 0.6, 0.3, -90], ["desk", 3.7, 1.0, 0]]


def in_cabin(b, s):
    """A settler's cabin: bed in the north-east corner, the stove under the chimney, a kitchen, a table for two."""
    zf = s["floor"]
    floor(b, s, FLOOR_WOOD, planks=0.6)
    rug(b, -1.0, 0.0, zf, 3.2, 2.2, col=(0.50, 0.40, 0.26))
    # bed + blanket + pillow, a chest at its foot
    b.box((4.0, 2.6, zf + 0.25), (2.0, 2.2, 0.5), b.m("bedframe", WOOD))
    b.box((4.0, 2.5, zf + 0.55), (1.9, 2.0, 0.14), b.m("blanket", (0.36, 0.44, 0.52)))
    b.box((4.0, 3.45, zf + 0.66), (1.6, 0.4, 0.12), b.m("pillow", (0.86, 0.84, 0.78)))
    block(b, 3.0, 1.5, 5.0, 3.7)
    crate(b, 4.0, 0.95, zf, 0.7, h=0.5, col=WOOD)
    # stove under the chimney, wood box
    b.box((1.6, 3.5, zf + 0.45), (0.9, 0.7, 0.9), b.m("stove", (0.20, 0.20, 0.21)))
    b.box((1.6, 3.13, zf + 0.4), (0.45, 0.04, 0.3), b.m("fire", (1.0, 0.55, 0.20)), glow=True)
    b.cyl((1.6, 3.6, zf + 2.0), 0.13, 2.2, b.m("pipe", STEEL), segs=8)
    block(b, 1.15, 3.15, 2.05, 3.85)
    b.lamps.append([1.6, 2.6, zf + 0.6, 0.8])
    # kitchen along the north wall (west part), a water tank
    b.box((-2.6, 3.5, zf + 0.45), (3.6, 0.7, 0.9), b.m("kitchen", (0.58, 0.54, 0.46)))
    b.box((-2.6, 3.5, zf + 0.92), (3.7, 0.76, 0.05), b.m("ctrtop", (0.30, 0.31, 0.32)))
    shelf(b, -2.6, 3.7, zf + 1.4, 3.0, 0.9, "S", items=1, seed=8, deep=0.3)
    block(b, -4.4, 3.15, -0.8, 3.9)
    b.cyl((-5.0, 3.4, zf + 0.7), 0.3, 1.4, b.m("watertank", SLATE), segs=12)
    block(b, -5.3, 3.1, -4.7, 3.7)
    # table and two chairs
    table_round(b, -1.0, 0.4, zf, r=0.55)
    chair(b, -1.9, 0.4, zf, 0.0)
    chair(b, -0.1, 0.4, zf, math.pi)
    b.cyl((-1.0, 0.4, zf + 0.86), 0.06, 0.16, b.m("lampglow", AMBER), glow=True, segs=8)
    b.lamps.append([-1.0, 0.4, zf + 1.4, 0.9])
    # shelf on the east wall, coats on pegs, wall lamp
    shelf(b, 5.3, -1.8, zf, 1.4, 1.8, "W", items=1, seed=9, deep=0.4)
    for i in range(3):
        b.box((5.4, -0.4 + i * 0.35, zf + 1.3), (0.12, 0.3, 0.8), b.m("coat%d" % i, [(0.30, 0.26, 0.22), (0.42, 0.30, 0.20), (0.26, 0.30, 0.34)][i]))
    wall_lamp(b, 5.55, 0.9, zf + 2.2, "W")
    wall_lamp(b, 0.2, 3.85, zf + 2.2, "S")
    s["spots"] = [["table", -1.9, 0.4, 0], ["stove", 1.6, 2.6, 90]]


def in_conthome(b, s):
    """A container home: bunk at the east end, a kitchenette on the north wall, a table by the window."""
    zf = s["floor"]
    floor(b, s, FLOOR_METAL, planks=1.0)
    b.box((4.6, 0.55, zf + 0.25), (2.0, 1.4, 0.5), b.m("bedframe", STEEL))
    b.box((4.6, 0.5, zf + 0.55), (1.9, 1.3, 0.14), b.m("blanket", (0.50, 0.36, 0.26)))
    b.box((5.45, 0.5, zf + 0.66), (0.35, 1.0, 0.12), b.m("pillow", (0.86, 0.84, 0.78)))
    block(b, 3.6, -0.15, 5.6, 1.25)
    b.box((0.0, 1.0, zf + 0.45), (2.6, 0.6, 0.9), b.m("kitchen", (0.58, 0.54, 0.46)))
    b.box((0.0, 1.0, zf + 0.92), (2.7, 0.66, 0.05), b.m("ctrtop", (0.30, 0.31, 0.32)))
    shelf(b, 0.0, 1.15, zf + 1.3, 2.4, 0.8, "S", items=1, seed=12, deep=0.25)
    block(b, -1.3, 0.7, 1.3, 1.3)
    b.box((-3.2, 0.6, zf + 0.72), (1.2, 0.8, 0.05), b.m("tabletop", WOOD))
    b.box((-3.2, 0.6, zf + 0.36), (0.08, 0.6, 0.72), b.m("tleg", GRAPHITE))
    block(b, -3.8, 0.2, -2.6, 1.0)
    chair(b, -3.2, -0.2, zf, math.pi / 2)
    crate(b, -5.2, 0.6, zf, 0.7, col=RUST)
    b.box((-3.2, 0.7, zf + 0.82), (0.12, 0.12, 0.14), b.m("lampglow", AMBER), glow=True)
    b.lamps.append([-3.2, 0.4, zf + 1.2, 0.8])
    wall_lamp(b, 3.0, 1.35, zf + 1.9, "S")
    wall_lamp(b, 5.85, -0.6, zf + 1.9, "W")
    s["spots"] = [["table", -3.2, -0.2, 90]]


def in_hab(b, s):
    """Habitat module: two bunk pairs on the north wall, lockers on the east wall, a mess table, a medical cot."""
    zf = s["floor"]
    floor(b, s, FLOOR_METAL, planks=0.9)
    for bx in (-3.0, 0.4):
        for z in (0.35, 1.55):
            b.box((bx, 3.6, zf + z), (2.1, 0.95, 0.12), b.m("bunk", STEEL))
            b.box((bx, 3.6, zf + z + 0.12), (2.0, 0.9, 0.12), b.m("blanket%d" % int(bx), (0.36, 0.44, 0.52) if bx < 0 else (0.48, 0.40, 0.30)))
        for sx in (-1.0, 1.0):
            b.box((bx + sx, 3.15, zf + 1.0), (0.05, 0.05, 2.0), b.m("tleg", GRAPHITE))
        block(b, bx - 1.05, 3.1, bx + 1.05, 4.1)
    for i in range(6):
        b.box((5.5, -2.8 + i * 0.6, zf + 1.0), (0.5, 0.55, 2.0), b.m("locker%d" % (i % 2), [(0.46, 0.50, 0.46), (0.42, 0.46, 0.44)][i % 2]))
        b.box((5.24, -2.8 + i * 0.6, zf + 1.4), (0.02, 0.3, 0.06), b.m("tleg", GRAPHITE))
    block(b, 5.2, -3.1, 5.8, 0.6)
    b.box((-1.5, -0.6, zf + 0.74), (3.0, 1.0, 0.05), b.m("tabletop", (0.50, 0.50, 0.48)))
    for sx in (-1.3, 1.3):
        b.box((-1.5 + sx, -0.6, zf + 0.37), (0.06, 0.8, 0.72), b.m("tleg", GRAPHITE))
    block(b, -3.0, -1.1, 0.0, -0.1)
    for cx in (-2.5, -1.5, -0.5):
        chair(b, cx, 0.2, zf, -math.pi / 2)
        chair(b, cx, -1.4, zf, math.pi / 2)
    b.box((3.4, 1.6, zf + 0.4), (1.0, 2.0, 0.12), b.m("cot", (0.82, 0.84, 0.82)))
    b.box((3.4, 1.6, zf + 0.2), (0.9, 1.9, 0.3), b.m("tleg", GRAPHITE))
    b.box((3.4, 2.75, zf + 1.4), (0.6, 0.1, 0.4), b.m("screen", (0.25, 0.62, 0.55)), glow=True)
    block(b, 2.9, 0.6, 3.9, 2.6)
    wall_lamp(b, -1.2, 4.28, zf + 2.6, "S")
    wall_lamp(b, 2.4, 4.28, zf + 2.6, "S")
    wall_lamp(b, 5.78, 1.6, zf + 2.6, "W")
    s["spots"] = [["mess", -1.5, 0.2, -90], ["cot", 3.4, 0.4, 90]]


def in_store(b, s):
    """Storage shed: pallet racks of crates, a cargo trolley, the roller door's track."""
    zf = s["floor"]
    floor(b, s, FLOOR_METAL, planks=1.5)
    b.box((-2.5, -4.1, zf + 0.005), (4.2, 0.12, 0.01), b.m("track", GRAPHITE))
    for rx, w in ((-4.0, 5.6), (2.6, 7.4)):
        rk = b.m("rack", (0.55, 0.36, 0.20))
        for z in (0.1, 1.3, 2.5):
            b.box((rx, 3.7, zf + z), (w, 1.0, 0.08), rk)
        for o in np.arange(-w / 2, w / 2 + 0.01, w / 3):
            b.box((rx + o, 3.7, zf + 1.6), (0.08, 1.0, 3.2), b.m("rackpost", (0.30, 0.30, 0.32)))
        rng = random.Random(int(rx * 10))
        for z in (0.14, 1.34, 2.54):
            x = rx - w / 2 + 0.5
            while x < rx + w / 2 - 0.4:
                ss = rng.uniform(0.6, 0.9)
                if rng.random() < 0.8:
                    b.box((x, 3.7, zf + z + ss / 2), (ss, 0.8, ss), b.m("crate%d" % rng.randrange(3), [OCHRE, RUST, SLATE][rng.randrange(3)]))
                x += ss + 0.15
        block(b, rx - w / 2, 3.2, rx + w / 2, 4.2)
    shelf(b, 6.9, -0.5, zf, 4.0, 2.6, "W", items=1, seed=21, deep=0.8)
    for (cx, cy, k) in ((-4.0, 0.0, 1.0), (-3.0, -0.4, 0.8), (1.0, 0.6, 0.9)):
        crate(b, cx, cy, zf, k, col=OCHRE if k > 0.85 else RUST)
    b.box((3.6, -1.6, zf + 0.35), (1.6, 0.9, 0.08), b.m("trolley", (0.65, 0.55, 0.18)))
    for sx in (-0.7, 0.7):
        for sy in (-0.35, 0.35):
            b.cyl((3.6 + sx, -1.6 + sy, zf + 0.12), 0.1, 0.06, b.m("tleg", GRAPHITE), segs=8, axis="Y")
    b.box((2.85, -1.6, zf + 0.75), (0.05, 0.8, 0.8), b.m("tleg", GRAPHITE))
    crate(b, 3.7, -1.6, zf + 0.4, 0.7)
    block(b, 2.8, -2.05, 4.4, -1.15)
    wall_lamp(b, -1.0, 4.28, zf + 3.0, "S")
    wall_lamp(b, 4.5, 4.28, zf + 3.0, "S")
    wall_lamp(b, 7.28, 2.4, zf + 3.0, "W")
    s["spots"] = [["trolley", 2.6, -1.6, 0]]



# ------------------------------------------------------------------ round 5 kinds (rendered on Grigor's PC)
def k_stall(b):
    """Market stall 4 x 3 m: a plank counter facing the street, a cloth awning on four poles, crates of goods,
    sacks, a lamp hung under the awning."""
    wood = b.m("stallwood", WOOD)
    dark = b.m("stalldark", tuple(c * 0.75 for c in WOOD))
    b.box((0, -1.1, 0.5), (3.8, 0.5, 1.0), wood)                     # counter
    b.box((0, -1.1, 1.03), (4.0, 0.62, 0.06), dark)
    for i in range(6):
        b.box((-1.65 + i * 0.66, -1.37, 0.5), (0.04, 0.02, 0.96), dark)   # plank seams
    for x, y in ((-1.9, -1.4), (1.9, -1.4), (-1.9, 1.3), (1.9, 1.3)):
        b.cyl((x, y, 1.25), 0.05, 2.5 if y < 0 else 2.8, b.m("pole", (0.40, 0.32, 0.24)), segs=6)
    b.tilt_box((0, -0.05, 2.62), (4.4, 3.4, 0.05), b.m("awning", (0.62, 0.30, 0.18)), rx=math.radians(-6))
    b.tilt_box((0, -1.78, 2.38), (4.4, 0.06, 0.34), b.m("awning_hem", (0.52, 0.24, 0.14)))
    # goods on the counter: trays of fruit and roots, jars, a scale
    rng = random.Random(51)
    goods = [(0.86, 0.52, 0.18), (0.62, 0.70, 0.30), (0.72, 0.24, 0.18), (0.88, 0.76, 0.40)]
    for i, gx in enumerate((-1.3, -0.4, 0.5)):
        b.box((gx, -1.1, 1.1), (0.7, 0.45, 0.08), b.m("tray", (0.36, 0.28, 0.20)))
        gm = b.m("goods%d" % i, goods[i])
        for k in range(7):
            b.dome((gx + rng.uniform(-0.28, 0.28), -1.1 + rng.uniform(-0.16, 0.16), 1.14), 0.09, 0.08, gm, segs=8)
    for k in range(4):
        b.cyl((1.15 + k * 0.17, -1.05, 1.17), 0.06, 0.16, b.m("jar", (0.55, 0.62, 0.58)), segs=8)
    # crates and sacks behind, a stool for the trader
    for x, y, s, col in ((-1.3, 0.8, 0.7, OCHRE), (-0.5, 0.9, 0.6, RUST), (-1.3, 0.8, 0.5, SLATE)):
        z = 0.0 if s > 0.55 else 0.7
        b.box((x, y, z + s / 2), (s, s, s), b.m("crate%s" % str(col), col))
    for x in (1.0, 1.45):
        b.dome((x, 0.9, 0.0), 0.32, 0.55, b.m("sack", (0.70, 0.62, 0.46)), segs=10)
    b.cyl((0.3, 0.2, 0.3), 0.18, 0.06, b.m("seat", (0.36, 0.22, 0.16)), segs=10)
    b.cyl((0.3, 0.2, 0.15), 0.03, 0.3, b.m("tleg", GRAPHITE), segs=6)
    # the lamp under the awning
    b.line((0.0, -0.6, 2.55), (0.0, -0.6, 2.1), 0.01, b.m("tleg", GRAPHITE))
    b.cyl((0.0, -0.6, 2.05), 0.12, 0.14, b.m("lampglow", AMBER), segs=10, glow=True)
    return 2.9, 2.2


def k_garage(b):
    """Repair garage 12 x 10 x 5 m: a wide bay door rolled half up on the south, a side door, a crane rail on the
    roof, oil drums and tyres out front."""
    top = prefab(b, 0, 0, 12, 10, 5.0, (0.58, 0.60, 0.58), 61, seams=2.0)
    # the bay: dark opening, roller door rolled up to 2.9 m, a warning band on its frame
    b.box((-1.5, -5.02, 1.45), (5.0, 0.06, 2.9), b.m("bay_dark", (0.10, 0.10, 0.11)))
    b.box((-1.5, -5.06, 3.75), (5.0, 0.06, 1.7), b.m("roller", STEEL))
    for z in np.arange(3.0, 4.6, 0.25):
        b.box((-1.5, -5.1, z), (4.9, 0.02, 0.04), b.m("rollerline", (0.42, 0.44, 0.46)))
    fr = b.m("bayframe", (0.70, 0.56, 0.20))
    for x in (-4.1, 1.1):
        b.box((x, -5.08, 2.3), (0.2, 0.1, 4.6), fr)
    b.box((-1.5, -5.08, 4.65), (5.4, 0.1, 0.2), fr)
    door(b, 4.0, -5.0)
    window(b, 4.0, -5.0, 3.6, w=1.4, h=0.8)
    window(b, -6.0, 1.5, 2.0, w=2.0, h=1.0, face="W")
    b.box((-1.5, -5.4, 4.95), (0.5, 0.3, 0.14), b.m("lamp_house", GRAPHITE))
    b.box((-1.5, -5.45, 4.88), (0.4, 0.2, 0.05), b.m("lampglow", AMBER), glow=True)
    b.box((2.5, -5.12, 4.4), (2.0, 0.08, 0.5), b.m("sign", (0.30, 0.42, 0.50)))
    # outside: drums, a tyre stack, a fuel can
    for x in (-5.4, -4.7):
        b.cyl((x, -5.9, 0.45), 0.3, 0.9, b.m("drum", (0.36, 0.44, 0.34)), segs=12)
    for k in range(3):
        b.cyl((5.3, -5.9, 0.12 + k * 0.24), 0.4, 0.22, b.m("tyre", (0.16, 0.16, 0.17)), segs=14)
    roof_unit(b, -3.0, 2.5, top)
    vent(b, 3.5, 3.0, top)
    return 5.4, 6.4


def k_watertower(b):
    """Water tower: a 3 m tank on four 7 m legs with cross bracing, a ladder and a down pipe."""
    st = b.m("wtleg", (0.46, 0.44, 0.40))
    for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
        b.line((x * 1.7, y * 1.7, 0), (x * 1.3, y * 1.3, 7.0), 0.1, st)
        b.box((x * 1.7, y * 1.7, 0.1), (0.5, 0.5, 0.2), b.m("plinth", (0.30, 0.29, 0.27)))
    for z in (2.4, 4.8):
        k = 1.7 - 0.4 * z / 7.0
        for a, c in (((-1, -1), (1, -1)), ((1, -1), (1, 1)), ((1, 1), (-1, 1)), ((-1, 1), (-1, -1))):
            b.line((a[0] * k, a[1] * k, z), (c[0] * k, c[1] * k, z), 0.05, st)
    b.box((0, 0, 7.05), (3.4, 3.4, 0.14), b.m("deck", GRAPHITE))
    tank = b.m("wtank", (0.50, 0.58, 0.62), grad=(0.62, 0.68, 0.70) and None)
    b.cyl((0, 0, 8.6), 1.6, 3.0, tank, segs=24)
    for z in (7.6, 8.6, 9.6):
        b.cyl((0, 0, z), 1.63, 0.06, b.m("hoop", (0.34, 0.36, 0.38)), segs=24)
    b.dome((0, 0, 10.1), 1.62, 0.5, tank, segs=24)
    b.line((0.6, -1.75, 0.2), (0.6, -1.75, 7.0), 0.03, b.m("ladder", GRAPHITE))
    b.line((0.9, -1.75, 0.2), (0.9, -1.75, 7.0), 0.03, b.m("ladder", GRAPHITE))
    for z in np.arange(0.5, 7.0, 0.4):
        b.line((0.6, -1.75, z), (0.9, -1.75, z), 0.015, b.m("ladder", GRAPHITE))
    b.line((-0.8, 0.0, 7.0), (-0.8, 0.0, 0.0), 0.08, b.m("pipe", STEEL))
    b.box((0.3, -1.66, 8.9), (0.9, 0.05, 0.45), b.m("sign", (0.30, 0.42, 0.50)))
    b.box((0.0, -1.68, 10.65), (0.2, 0.2, 0.12), b.m("redlamp", RED), glow=True)
    return 10.8, 2.0


def k_pump(b):
    """Rover fuel island 5 x 3 m: a raised slab, two pumps with lit screens and hoses, a small canopy on two posts."""
    b.box((0, 0, 0.12), (5.0, 2.2, 0.24), b.m("slab", (0.45, 0.44, 0.41)))
    b.box((0, -1.08, 0.12), (5.0, 0.06, 0.25), b.m("kerb", (0.70, 0.56, 0.20)))
    for x in (-1.2, 1.2):
        b.box((x, 0, 1.0), (0.7, 0.5, 1.6), b.m("pump", (0.62, 0.62, 0.58)))
        b.box((x, -0.26, 1.35), (0.45, 0.04, 0.3), b.m("pscreen", (0.30, 0.75, 0.62)), glow=True)
        b.box((x, 0, 1.85), (0.75, 0.55, 0.12), b.m("pumptop", (0.70, 0.22, 0.16)))
        b.line((x + 0.36, -0.1, 1.3), (x + 0.6, -0.5, 0.5), 0.03, b.m("hose", (0.12, 0.12, 0.12)))
    for x in (-2.3, 2.3):
        b.cyl((x, 0.6, 1.6), 0.08, 3.2, b.m("post", STEEL), segs=8)
    b.box((0, 0.1, 3.25), (5.6, 2.8, 0.16), b.m("canopy", (0.72, 0.70, 0.66)))
    b.box((0, -1.28, 3.2), (5.6, 0.06, 0.3), b.m("canopyband", (0.70, 0.22, 0.16)))
    b.box((0, 0.1, 3.15), (3.0, 0.4, 0.04), b.m("lampglow", AMBER), glow=True)
    return 3.4, 2.8


def in_garage(b, s):
    """The garage bay: a vehicle up on a two-post lift, a workbench and tool wall on the north wall, an engine hoist,
    tyres, a welder, oil on the floor."""
    zf = s["floor"]
    floor(b, s, FLOOR_METAL, planks=1.2)
    for (x, y, w, d) in ((-1.0, -0.6, 2.6, 1.8), (2.0, 1.6, 1.4, 1.0)):
        b.box((x, y, zf + 0.016), (w, d, 0.004), b.m("oilstain", (0.24, 0.24, 0.25)))
    b.box((-1.5, -3.6, zf + 0.012), (0.12, 2.4, 0.004), b.m("track", (0.70, 0.56, 0.20)))
    b.box((-3.7, -1.0, zf + 0.012), (0.12, 6.0, 0.004), b.m("track", (0.70, 0.56, 0.20)))
    # the lift and a buggy on it
    lift = b.m("lift", (0.70, 0.56, 0.20))
    for x in (-2.9, 0.1):
        b.box((x, 0.3, zf + 1.4), (0.3, 0.3, 2.8), lift)
        b.box((x + (0.5 if x < 0 else -0.5), 0.3, zf + 1.1), (0.9, 0.16, 0.1), lift)
    block(b, -3.1, 0.1, -2.7, 0.5)
    block(b, -0.1, 0.1, 0.3, 0.5)
    car = b.m("buggy", (0.40, 0.46, 0.38))
    b.box((-1.4, 0.3, zf + 1.45), (2.6, 1.6, 0.35), car)
    b.box((-1.7, 0.3, zf + 1.85), (1.2, 1.3, 0.45), b.m("buggycab", (0.24, 0.28, 0.30)))
    for wx in (-2.4, -0.4):
        for wy in (-0.5, 1.1):
            b.cyl((wx, wy, zf + 1.3), 0.34, 0.26, b.m("tyre", (0.16, 0.16, 0.17)), segs=14, axis="Y")
    # workbench + vice + tools, tool wall above it
    b.box((2.8, 4.35, zf + 0.45), (3.6, 0.8, 0.9), b.m("bench", STEEL))
    b.box((2.8, 4.35, zf + 0.92), (3.7, 0.86, 0.05), b.m("ctrtop", (0.30, 0.31, 0.32)))
    b.box((1.6, 4.2, zf + 1.05), (0.25, 0.2, 0.2), b.m("vice", (0.30, 0.42, 0.50)))
    block(b, 0.95, 3.9, 4.65, 4.8)
    b.box((2.8, 4.74, zf + 1.9), (3.6, 0.04, 1.3), b.m("pegboard", (0.52, 0.44, 0.34)))
    rng = random.Random(62)
    for k in range(14):
        tx = 1.2 + k * 0.23
        th = rng.uniform(0.25, 0.6)
        b.box((tx, 4.7, zf + 2.2 - th / 2), (0.06, 0.03, th), b.m("tool%d" % (k % 3), [STEEL, RED, GRAPHITE][k % 3]))
    # parts shelf on the east wall, tyres, the engine hoist, a welder with a lit dial
    shelf(b, 5.55, 1.2, zf, 2.2, 2.4, "W", items=1, seed=63, deep=0.5)
    for k in range(4):
        b.cyl((5.2, -2.2, zf + 0.12 + k * 0.24), 0.4, 0.22, b.m("tyre", (0.16, 0.16, 0.17)), segs=14)
    block(b, 4.8, -2.6, 5.6, -1.8)
    ho = b.m("hoist", RED)
    b.line((2.6, -1.4, zf + 0.1), (2.6, -0.4, zf + 2.4), 0.06, ho)
    b.line((2.6, 0.6, zf + 0.1), (2.6, -0.4, zf + 2.4), 0.06, ho)
    b.line((2.6, -0.4, zf + 2.4), (1.6, -0.4, zf + 2.2), 0.06, ho)
    b.line((1.6, -0.4, zf + 2.2), (1.6, -0.4, zf + 1.4), 0.015, b.m("tleg", GRAPHITE))
    b.box((1.6, -0.4, zf + 1.25), (0.5, 0.4, 0.35), b.m("engine", (0.30, 0.30, 0.32)))
    block(b, 2.3, -1.5, 2.9, 0.7)
    b.box((-4.8, 3.9, zf + 0.45), (0.6, 0.5, 0.9), b.m("welder", (0.30, 0.42, 0.50)))
    b.box((-4.8, 3.64, zf + 0.7), (0.25, 0.02, 0.15), b.m("dial", (0.95, 0.60, 0.25)), glow=True)
    block(b, -5.1, 3.65, -4.5, 4.15)
    for k in range(2):
        b.cyl((-5.2 + k * 0.7, 4.4, zf + 0.45), 0.3, 0.9, b.m("drum", (0.36, 0.44, 0.34)), segs=12)
    block(b, -5.5, 4.1, -4.2, 4.7)
    wall_lamp(b, -2.0, 4.78, zf + 3.4, "S", col=(0.85, 0.92, 0.95))
    wall_lamp(b, 2.6, 4.78, zf + 3.4, "S", col=(0.85, 0.92, 0.95))
    wall_lamp(b, 5.78, -1.0, zf + 3.4, "W", col=(0.85, 0.92, 0.95))
    s["spots"] = [["mechanic", 1.0, 0.2, 180], ["bench", 2.8, 3.6, 90]]

# ------------------------------------------------------------------ round 6 kinds + walk-ins (rendered on Grigor's PC)
def _cyl_cutter(cx, cy, r, z0, z1):
    bpy.ops.mesh.primitive_cylinder_add(vertices=64, radius=r, depth=z1 - z0, location=(cx, cy, (z0 + z1) / 2))
    ob = bpy.context.object
    ob.hide_render = True
    return ob


def _dome_cutter(r, h, z):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=48, ring_count=24, radius=1.0, location=(0, 0, z))
    ob = bpy.context.object
    ob.scale = (r, r, h)
    ob.hide_render = True
    return ob


def _half_cutter(c, z0):
    """Everything on the camera side of the line x + y = c * sqrt(2) (south-west of it), from z0 up."""
    n = Vector((1, 1, 0)).normalized()
    ctr = n * (c - 100.0)
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(ctr.x, ctr.y, (z0 + 60.0) / 2))
    ob = bpy.context.object
    ob.scale = (200.0, 400.0, 60.0 - z0)
    ob.rotation_euler = (0, 0, math.radians(45))
    ob.hide_render = True
    return ob


def ring_lamp(b, ang, r, z, col=AMBER):
    """A lamp on a round wall at angle ang (radians from east), facing the room's centre."""
    x, y = math.cos(ang) * r, math.sin(ang) * r
    b.box((x, y, z), (0.12, 0.34, 0.22), b.m("lamp_house", GRAPHITE), rot=ang)
    b.box((x - math.cos(ang) * 0.07, y - math.sin(ang) * 0.07, z - 0.02), (0.04, 0.26, 0.14), b.m("lampglow", col),
          glow=True, rot=ang)
    b.lamps.append([round(x - math.cos(ang) * 0.6, 2), round(y - math.sin(ang) * 0.6, 2), round(z, 2), 1.0])


def in_dome(b, s):
    """The habitat dome is Halden's clinic: two med beds against the curved wall, a scanner hood over one, a supply
    cabinet, a treatment cart, a desk with a terminal, a privacy curtain on a rail, a plant by the door."""
    zf = s["floor"]
    R = s["round"]
    b.cyl((0, 0, zf - 0.01), R - 0.02, 0.04, b.m("floor", (0.56, 0.58, 0.56)), segs=64)
    rng = random.Random(71)
    for i in range(7):
        a = rng.uniform(0, math.tau)
        rr = rng.uniform(0.5, R - 1.4)
        b.cyl((math.cos(a) * rr, math.sin(a) * rr, zf + 0.012 + i * 0.0002), rng.uniform(0.5, 1.2), 0.004,
              b.m("patch%d" % (i % 2), [(0.53, 0.55, 0.53), (0.60, 0.61, 0.59)][i % 2]), segs=20)
    b.cyl((0, 0, zf + 0.013), 1.6, 0.004, b.m("floorring", (0.46, 0.60, 0.58)), segs=40)
    b.cyl((0, 0, zf + 0.014), 1.45, 0.004, b.m("floor", (0.56, 0.58, 0.56)), segs=40)
    # skirting shadow on the back curve
    for k in range(16):
        a = math.radians(-35 + k * 8)
        b.box((math.cos(a) * (R - 0.05), math.sin(a) * (R - 0.05), zf + 0.06), (0.06, 0.7, 0.12), b.m("skirt", GRAPHITE), rot=a)
    white = b.m("medwhite", (0.84, 0.86, 0.84))
    frame = b.m("medframe", (0.46, 0.50, 0.52))
    sheet = b.m("sheet", (0.62, 0.74, 0.80))
    # bed 1 along the north curve, with the scanner hood
    for (bx, by, rot) in ((-1.4, 3.3, 0.0), (3.3, -0.2, math.pi / 2)):
        b.box((bx, by, zf + 0.42), (2.0, 0.9, 0.12), frame, rot=rot)
        b.box((bx, by, zf + 0.53), (1.9, 0.84, 0.12), sheet, rot=rot)
        hx, hy = (bx - 0.75, by) if rot == 0 else (bx, by - 0.75)
        b.box((hx, hy, zf + 0.62), (0.4, 0.6, 0.1) if rot == 0 else (0.6, 0.4, 0.1), white)
        for sx in (-0.85, 0.85):
            for sy in (-0.35, 0.35):
                ox, oy = (sx, sy) if rot == 0 else (sy, sx)
                b.box((bx + ox, by + oy, zf + 0.2), (0.05, 0.05, 0.4), b.m("tleg", GRAPHITE))
        if rot == 0:
            block(b, bx - 1.0, by - 0.45, bx + 1.0, by + 0.45)
        else:
            block(b, bx - 0.45, by - 1.0, bx + 0.45, by + 1.0)
    hood = b.m("hood", (0.70, 0.72, 0.70))
    for sx in (-0.95, 0.95):
        b.box((-1.4 + sx, 3.75, zf + 1.1), (0.12, 0.12, 2.2), frame)
    b.box((-1.4, 3.3, zf + 2.15), (2.1, 1.1, 0.16), hood)
    b.box((-1.4, 3.3, zf + 2.06), (1.7, 0.7, 0.03), b.m("hoodglow", (0.70, 0.92, 0.90)), glow=True)
    b.box((-0.1, 3.9, zf + 1.5), (0.5, 0.06, 0.4), b.m("screen", (0.25, 0.62, 0.55)), glow=True)
    # supply cabinet on the north-east curve, facing the room
    a = math.radians(45)
    cx, cy = math.cos(a) * (R - 0.55), math.sin(a) * (R - 0.55)
    b.box((cx, cy, zf + 1.0), (0.6, 1.6, 2.0), white, rot=a)
    for k in range(3):
        z = zf + 0.45 + k * 0.6
        b.box((cx - math.cos(a) * 0.31, cy - math.sin(a) * 0.31, z), (0.02, 1.5, 0.04), b.m("tleg", GRAPHITE), rot=a)
    b.box((cx - math.cos(a) * 0.32, cy - math.sin(a) * 0.32, zf + 1.75), (0.02, 0.3, 0.3), b.m("redcross", RED), rot=a)
    block(b, cx - 0.65, cy - 0.65, cx + 0.65, cy + 0.65)
    # treatment cart, desk + terminal + chair, an oxygen bottle, the curtain rail, a plant by the door
    b.box((1.2, 1.8, zf + 0.45), (0.7, 0.5, 0.06), b.m("ctrtop", (0.62, 0.64, 0.64)))
    b.box((1.2, 1.8, zf + 0.85), (0.7, 0.5, 0.04), b.m("ctrtop", (0.62, 0.64, 0.64)))
    for sx in (-0.32, 0.32):
        for sy in (-0.22, 0.22):
            b.box((1.2 + sx, 1.8 + sy, zf + 0.45), (0.03, 0.03, 0.9), b.m("tleg", GRAPHITE))
    for k in range(4):
        b.box((1.0 + k * 0.14, 1.8, zf + 0.93), (0.08, 0.08, 0.12), b.m("item%d" % (k % 3), [RED, SLATE, (0.62, 0.60, 0.55)][k % 3]))
    block(b, 0.8, 1.5, 1.6, 2.1)
    b.box((-3.3, 0.6, zf + 0.74), (0.8, 1.6, 0.05), b.m("tabletop", (0.50, 0.50, 0.48)))
    b.box((-3.3, 0.6, zf + 0.37), (0.7, 1.5, 0.72), b.m("deskbody", (0.42, 0.44, 0.44)))
    b.box((-3.55, 0.6, zf + 1.05), (0.05, 0.6, 0.4), b.m("screen", (0.25, 0.62, 0.55)), glow=True)
    block(b, -3.75, -0.25, -2.85, 1.45)
    chair(b, -2.4, 0.6, zf, math.pi)
    b.cyl((2.2, 3.4, zf + 0.6), 0.13, 1.2, b.m("o2", (0.30, 0.52, 0.36)), segs=10)
    b.cyl((2.2, 3.4, zf + 1.25), 0.05, 0.12, b.m("tleg", GRAPHITE), segs=6)
    cur = b.m("curtain", (0.56, 0.70, 0.70))
    for k in range(6):
        a = math.radians(112 + k * 6)
        b.box((math.cos(a) * 2.9 + 0.6, math.sin(a) * 2.2 + 0.9, zf + 1.1), (0.05, 0.5, 1.8), cur, rot=a + 0.3 * (k % 2))
    b.cyl((-2.0, -3.2, zf + 0.25), 0.3, 0.5, b.m("pot", RUST), segs=12)
    for k in range(5):
        b.dome((-2.0 + rng.uniform(-0.2, 0.2), -3.2 + rng.uniform(-0.2, 0.2), zf + 0.5 + k * 0.12), 0.3 - k * 0.04, 0.3,
               b.m("leaf%d" % (k % 2), [(0.30, 0.46, 0.26), (0.38, 0.54, 0.30)][k % 2]), segs=10)
    block(b, -2.35, -3.55, -1.65, -2.85)
    for ang in (100, 60, 20):
        ring_lamp(b, math.radians(ang), R - 0.66, zf + 2.3, col=(0.90, 0.95, 0.96))
    s["spots"] = [["medic", -1.4, 2.4, -90], ["desk", -2.4, 0.6, 180], ["cart", 1.2, 1.2, 90]]


def in_shed(b, s):
    """The vehicle shed becomes a workshop: a cargo hauler parked in the bay, a workbench and tool wall on the back
    wall, a tyre stack, a parts rack on the east wall, an oil stain and tool chest."""
    zf = s["floor"]
    floor(b, s, (0.40, 0.38, 0.35), planks=1.4)
    b.box((0.3, -0.4, zf + 0.016), (2.6, 1.8, 0.004), b.m("oilstain", (0.24, 0.23, 0.22)))
    # the hauler: a flatbed with a cab, four wheels
    hm = b.m("hauler", (0.62, 0.50, 0.22))
    b.box((-0.4, -0.6, zf + 0.75), (3.6, 1.7, 0.3), hm)
    b.box((1.0, -0.6, zf + 1.35), (1.0, 1.6, 0.9), b.m("haulcab", (0.58, 0.47, 0.22)))
    b.box((1.52, -0.6, zf + 1.5), (0.04, 1.3, 0.5), b.m("glass", GLASS))
    b.box((-1.2, -0.6, zf + 1.05), (1.6, 1.5, 0.3), b.m("crate%s" % str(SLATE), SLATE))
    for wx in (-1.6, 0.9):
        for wy in (-1.45, 0.25):
            b.cyl((wx, wy, zf + 0.38), 0.38, 0.3, b.m("tyre", (0.16, 0.16, 0.17)), segs=14, axis="Y")
    block(b, -2.2, -1.6, 1.6, 0.4)
    b.box((-2.2, 2.6, zf + 0.45), (2.8, 0.8, 0.9), b.m("bench", STEEL))
    b.box((-2.2, 2.6, zf + 0.92), (2.9, 0.86, 0.05), b.m("ctrtop", (0.30, 0.31, 0.32)))
    b.box((-2.2, 3.06, zf + 1.8), (2.8, 0.04, 1.2), b.m("pegboard", (0.52, 0.44, 0.34)))
    rng = random.Random(81)
    for k in range(11):
        th = rng.uniform(0.25, 0.6)
        b.box((-3.3 + k * 0.22, 3.02, zf + 2.1 - th / 2), (0.06, 0.03, th), b.m("tool%d" % (k % 3), [STEEL, RED, GRAPHITE][k % 3]))
    block(b, -3.65, 2.15, -0.75, 3.1)
    b.box((1.2, 2.7, zf + 0.5), (0.8, 0.5, 1.0), b.m("chest", RED))
    for k in range(4):
        b.box((1.2, 2.44, zf + 0.25 + k * 0.22), (0.7, 0.02, 0.03), b.m("tleg", GRAPHITE))
    block(b, 0.8, 2.45, 1.6, 2.95)
    shelf(b, 4.35, 0.2, zf, 3.0, 2.4, "W", items=1, seed=82, deep=0.5)
    for k in range(3):
        b.cyl((3.6, 2.5, zf + 0.12 + k * 0.24), 0.4, 0.22, b.m("tyre", (0.16, 0.16, 0.17)), segs=14)
    block(b, 3.2, 2.1, 4.0, 2.9)
    wall_lamp(b, -1.5, 3.08, zf + 3.4, "S", col=(0.85, 0.92, 0.95))
    wall_lamp(b, 2.4, 3.08, zf + 3.4, "S", col=(0.85, 0.92, 0.95))
    wall_lamp(b, 4.58, -1.6, zf + 3.4, "W")
    s["spots"] = [["mechanic", 2.2, -0.4, 180], ["bench", -2.2, 1.9, 90]]


def k_greenhouse(b):
    """Hydroponic greenhouse 10 x 6 m: a low kick wall, steel frame, glass walls and a glass gable roof; at night the
    grow lights make it a lantern."""
    b.box((0, 0, 0.09), (10.2, 6.2, 0.18), b.m("plinth", (0.30, 0.29, 0.27)))
    kick = b.m("kick", DIRT, grad=(ALLOY2, 1.6))
    b.box((0, -2.9, 0.45), (10.0, 0.2, 0.6), kick)
    b.box((0, 2.9, 0.45), (10.0, 0.2, 0.6), kick)
    b.box((-4.9, 0, 0.45), (0.2, 6.0, 0.6), kick)
    b.box((4.9, 0, 0.45), (0.2, 6.0, 0.6), kick)
    gl = b.m("ghglass", (0.56, 0.68, 0.68))
    glr = b.m("ghglassroof", (0.64, 0.74, 0.74))
    st = b.m("ghframe", (0.70, 0.71, 0.70))
    for y in (-2.93, 2.93):
        b.box((0, y, 1.75), (9.8, 0.04, 2.1), gl, glow=True)
    for x in (-4.93, 4.93):
        b.box((x, 0, 1.75), (0.04, 5.8, 2.1), gl, glow=True)
    for i in range(9):
        x = -5.0 + i * 1.25
        for y in (-3.0, 3.0):
            b.box((x, y, 1.6), (0.1, 0.1, 2.4), st)
    for i in range(1, 5):
        y = -3.0 + i * 1.2
        for x in (-5.0, 5.0):
            b.box((x, y, 1.6), (0.1, 0.1, 2.4), st)
    for y in (-3.0, 3.0):
        b.box((0, y, 2.82), (10.1, 0.12, 0.12), st)
    for x in (-5.0, 5.0):
        b.box((x, 0, 2.82), (0.12, 6.1, 0.12), st)
    # gable roof: two glass slopes, ridge beam, rafters, gable glass triangles
    pitch = math.atan2(1.0, 3.0)
    for sgn in (-1, 1):
        b.tilt_box((0, sgn * 1.5, 3.33), (9.9, 3.16, 0.04), glr, rx=-sgn * pitch)
        for i in range(9):
            b.tilt_box((-5.0 + i * 1.25, sgn * 1.5, 3.36), (0.08, 3.2, 0.08), st, rx=-sgn * pitch)
    b.box((0, 0, 3.86), (10.2, 0.14, 0.14), st)
    for x in (-4.97, 4.97):
        me = bpy.data.meshes.new("gable")
        me.from_pydata([(x, -3.0, 2.88), (x, 3.0, 2.88), (x, 0.0, 3.86)], [], [(0, 1, 2)])
        ob = bpy.data.objects.new("gable", me)
        bpy.context.collection.objects.link(ob)
        ob.data.materials.append(glr)
        C.attach(ob, b.root)
    door(b, -3.0, -3.0, lamp=True)
    # outside: a water barrel with a pipe into the wall, seed sacks
    b.cyl((4.2, -3.7, 0.55), 0.45, 1.1, b.m("barrel", (0.30, 0.42, 0.50)), segs=14)
    b.line((4.2, -3.4, 1.0), (4.2, -3.0, 1.0), 0.04, b.m("pipe", STEEL))
    for x in (2.9, 3.4):
        b.dome((x, -3.6, 0.0), 0.3, 0.5, b.m("sack", (0.70, 0.62, 0.46)), segs=10)
    return 3.95, 4.2


def _plant(b, x, y, z, rng, scale=1.0):
    greens = [(0.30, 0.50, 0.24), (0.40, 0.58, 0.28), (0.26, 0.42, 0.24), (0.48, 0.60, 0.30)]
    k = rng.randrange(3)
    if k == 0:       # leafy head
        for j in range(3):
            b.dome((x + rng.uniform(-0.08, 0.08), y + rng.uniform(-0.08, 0.08), z), (0.24 - j * 0.05) * scale, (0.22 + j * 0.06) * scale,
                   b.m("leaf%d" % rng.randrange(4), greens[rng.randrange(4)]), segs=10)
    elif k == 1:     # vine on a cane with fruit
        b.line((x, y, z), (x, y, z + 1.1 * scale), 0.012, b.m("cane", (0.60, 0.52, 0.36)))
        for j in range(4):
            b.dome((x + rng.uniform(-0.12, 0.12), y + rng.uniform(-0.12, 0.12), z + 0.25 + j * 0.22 * scale), 0.16 * scale, 0.2 * scale,
                   b.m("leaf%d" % rng.randrange(4), greens[rng.randrange(4)]), segs=8)
        b.dome((x + 0.1, y - 0.1, z + 0.55), 0.06, 0.07, b.m("fruit", (0.82, 0.30, 0.18)), segs=8)
    else:            # tall grass-like crop
        for j in range(5):
            a = rng.uniform(0, math.tau)
            b.line((x, y, z), (x + math.cos(a) * 0.15, y + math.sin(a) * 0.15, z + rng.uniform(0.5, 0.8) * scale), 0.02,
                   b.m("leaf%d" % rng.randrange(4), greens[rng.randrange(4)]))


def in_greenhouse(b, s):
    """Inside: three long troughs of crops under grow-light bars, a potting bench, a water tank with a hose."""
    # the glass stays plain glass in the cutaway (the lamps light the room instead)
    b.glow[:] = [o for o in b.glow if not (o.data.materials and o.data.materials[0].name.startswith("ghglass"))]
    zf = s["floor"]
    floor(b, s, (0.46, 0.40, 0.32), planks=1.0)
    rng = random.Random(91)
    tr = b.m("trough", (0.52, 0.54, 0.52))
    soil = b.m("soil", (0.30, 0.22, 0.16))
    bar = b.m("growbar", (0.96, 0.86, 0.70))
    for ty in (1.7, 0.0):
        b.box((0.9, ty, zf + 0.35), (6.4, 0.9, 0.7), tr)
        b.box((0.9, ty, zf + 0.71), (6.2, 0.8, 0.02), soil)
        for k in range(12):
            _plant(b, -2.0 + k * 0.53, ty + rng.uniform(-0.15, 0.15), zf + 0.72, rng)
        block(b, -2.3, ty - 0.45, 4.1, ty + 0.45)
        b.box((0.9, ty, zf + 2.25), (6.0, 0.16, 0.06), b.m("lamp_house", GRAPHITE))
        b.box((0.9, ty, zf + 2.21), (5.8, 0.1, 0.03), bar, glow=True)
        for x in (-2.0, 3.8):
            b.line((x, ty, zf + 0.7), (x, ty, zf + 2.25), 0.02, b.m("tleg", GRAPHITE))
        b.lamps.append([-0.6, round(ty, 2), round(zf + 2.1, 2), 0.9])
        b.lamps.append([2.4, round(ty, 2), round(zf + 2.1, 2), 0.9])
    # third trough along the back wall, taller vines
    b.box((0.9, 2.5, zf + 0.25), (6.4, 0.5, 0.5), tr)
    for k in range(10):
        _plant(b, -2.0 + k * 0.64, 2.5, zf + 0.52, rng, scale=1.4)
    block(b, -2.3, 2.25, 4.1, 2.8)
    # potting bench on the west, a water tank and hose reel in the east corner
    b.box((-4.0, 1.2, zf + 0.45), (1.0, 2.6, 0.9), b.m("bench", WOOD))
    for k in range(5):
        b.cyl((-4.0, 0.2 + k * 0.48, zf + 1.0), 0.12, 0.2, b.m("pot", RUST), segs=10)
        _plant(b, -4.0, 0.2 + k * 0.48, zf + 1.1, rng, scale=0.5)
    block(b, -4.55, -0.15, -3.45, 2.55)
    b.cyl((4.2, -1.9, zf + 0.6), 0.5, 1.2, b.m("barrel", (0.30, 0.42, 0.50)), segs=14)
    b.cyl((3.2, -2.3, zf + 0.5), 0.3, 0.12, b.m("reel", (0.70, 0.22, 0.16)), segs=12, axis="Y")
    block(b, 3.65, -2.45, 4.75, -1.35)
    s["spots"] = [["grower", 0.9, -0.9, 90], ["bench", -3.2, 1.2, 180]]


def k_dish(b):
    """Comms dish on a pedestal: a 4 m bowl tipped up toward the southern sky, a feed horn on three struts, an
    equipment cabinet with a lit panel, a red beacon on the feed."""
    b.box((0, 0, 0.15), (3.4, 3.4, 0.3), b.m("plinth", (0.30, 0.29, 0.27)))
    ped = b.m("pedestal", (0.62, 0.62, 0.58))
    b.cyl((0, 0, 1.55), 0.45, 2.5, ped, segs=16)
    b.cyl((0, 0, 2.95), 0.65, 0.3, b.m("bearing", GRAPHITE), segs=16)
    for sx in (-0.9, 0.9):
        b.box((sx, 0, 3.5), (0.16, 0.5, 1.0), ped)
    # the bowl: a cap of a sphere, opened upward, then tipped 40 degrees from straight up toward the south-west
    bpy.ops.mesh.primitive_uv_sphere_add(segments=40, ring_count=20, radius=3.0, location=(0, 0, 0))
    ob = bpy.context.object
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.z > -2.25], context="VERTS")
    bmesh.ops.translate(bm, verts=bm.verts, vec=(0, 0, 3.0))
    bm.to_mesh(ob.data)
    bm.free()
    ob.data.materials.append(b.m("bowl", (0.80, 0.80, 0.76)))
    bpy.ops.object.shade_smooth()
    ob.location = (0, 0, 3.7)
    ob.rotation_euler = (math.radians(55), 0, math.radians(-15))
    C.attach(ob, b.root)
    bpy.context.view_layer.update()
    mw = ob.matrix_world
    axis = (mw.to_3x3() @ Vector((0, 0, 1))).normalized()
    c0 = mw @ Vector((0, 0, 0))
    feed = c0 + axis * 1.7
    for k in range(3):
        a = k * math.tau / 3
        rim = mw @ Vector((math.cos(a) * 1.9, math.sin(a) * 1.9, 0.6))
        b.line(tuple(rim), tuple(feed), 0.03, b.m("strut", STEEL))
    b.line(tuple(c0 + axis * 1.4), tuple(feed + axis * 0.2), 0.12, b.m("feed", GRAPHITE))
    b.box(tuple(feed + axis * 0.3), (0.16, 0.16, 0.12), b.m("redlamp", RED), glow=True)
    # cabinet with a lit panel, a cable run
    b.box((1.2, -1.3, 0.85), (0.9, 0.6, 1.1), b.m("cabinet", (0.42, 0.48, 0.50)))
    b.box((1.2, -1.61, 1.0), (0.5, 0.02, 0.3), b.m("pscreen", (0.30, 0.75, 0.62)), glow=True)
    b.line((0.7, -1.2, 0.35), (0.3, -0.3, 0.35), 0.04, b.m("hose", (0.12, 0.12, 0.12)))
    return 7.4, 2.6


# per kind: interior air rect (local m), floor top, back wall height, walls (outer rect), doors on the south wall
# [x, gap width], the furnishing function
INSIDE = {
    "town_cantina": {"inner": [-7.28, -5.78, 7.28, 5.78], "walls": [-7.5, -6.0, 7.5, 6.0], "floor": 0.3, "back": 4.5,
                     "doors": [[-2.0, 1.8]], "fn": in_cantina},
    "town_office": {"inner": [-5.8, -2.8, 5.8, 2.8], "walls": [-6.0, -3.0, 6.0, 3.0], "floor": 0.3, "back": 3.1,
                    "doors": [[-3.5, 1.3]], "fn": in_office},
    "town_cabin": {"inner": [-5.5, -4.0, 5.5, 4.0], "walls": [-5.7, -4.2, 5.7, 4.2], "floor": 0.3, "back": 3.2,
                   "doors": [[-1.0, 1.3]], "fn": in_cabin},
    "town_conthome": {"inner": [-5.88, -1.38, 5.88, 1.38], "walls": [-6.0, -1.5, 6.0, 1.5], "floor": 0.3, "back": 2.85,
                      "doors": [[1.5, 1.3]], "fn": in_conthome},
    "town_hab": {"inner": [-5.8, -4.3, 5.8, 4.3], "walls": [-6.0, -4.5, 6.0, 4.5], "floor": 0.3, "back": 4.2,
                 "doors": [[-2.5, 1.3]], "fn": in_hab},
    "town_garage": {"inner": [-5.8, -4.8, 5.8, 4.8], "walls": [-6.0, -5.0, 6.0, 5.0], "floor": 0.3, "back": 5.0,
                    "doors": [[-1.5, 5.0], [4.0, 1.3]], "fn": in_garage},
    "town_store": {"inner": [-7.3, -4.3, 7.3, 4.3], "walls": [-7.5, -4.5, 7.5, 4.5], "floor": 0.3, "back": 4.0,
                   "doors": [[-2.5, 4.4], [3.5, 1.3]], "fn": in_store},
    # round 6: the dome is round (air = a cylinder, the back half kept along x + y > 0), "solid" = porch side walls;
    # "walls" is only its bounding box there
    "town_dome": {"inner": [-4.8, -4.8, 4.8, 4.8], "round": 4.8, "walls": [-5.3, -6.4, 5.3, 5.3], "floor": 0.3,
                  "back": 3.0, "doors": [[0.0, 1.3]], "solid": [[-1.2, -6.3, -0.9, -4.7], [0.9, -6.3, 1.2, -4.7]],
                  "fn": in_dome},
    "town_shed": {"inner": [-4.6, -3.4, 4.6, 3.1], "walls": [-5.0, -3.5, 5.0, 3.5], "floor": 0.08, "back": 4.5,
                  "doors": [[0.0, 9.2]], "fn": in_shed},
    "town_greenhouse": {"inner": [-4.8, -2.8, 4.8, 2.8], "walls": [-5.0, -3.0, 5.0, 3.0], "floor": 0.2, "back": 2.9,
                        "doors": [[-3.0, 1.3]], "fn": in_greenhouse},
}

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
    "town_stall": (k_stall, ["shop", "cover"], 4.2, 3.0),
    "town_garage": (k_garage, ["building", "enter", "repair"], 12, 10),
    "town_watertower": (k_watertower, ["water", "landmark", "climb"], 4.0, 4.0),
    "town_pump": (k_pump, ["fuel"], 5.0, 2.8),
    "town_greenhouse": (k_greenhouse, ["building", "enter", "food"], 10.4, 6.4),
    "town_dish": (k_dish, ["landmark", "comms"], 5.0, 5.0),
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


def kind_pass(b):
    cols = {"g": C.mat("_kg", (0, 1, 0)), "b": C.mat("_kb", (0, 0, 1)), "": C.mat("_k0", (0, 0, 0))}
    of = {ob.name: k for ob, k in b.kinds}
    saved = {}
    for ob in b.root.children_recursive:
        if ob.type != "MESH":
            continue
        saved[ob.name] = [s.material for s in ob.material_slots]
        for s in ob.material_slots:
            s.material = cols[of.get(ob.name, "")]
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
    sc.cycles.samples = int(os.environ.get("SHIP_AO", "24"))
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


CLOSE_ONLY = [None] # close.py: the close view needs the colour alone, three times finer
WEARS = {}          # piece -> the wear layer it is made with (critters.worn)


def build_one(name, sc, tmp, cut=False):
    fn, mech, fw, fd = KINDS[name]
    if cut and INSIDE[name].get("cut_size"):
        fw, fd = INSIDE[name]["cut_size"]          # (Lowhollow is far bigger inside than the ledge that shows of it)
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob, do_unlink=True)
    C.MATS.clear()
    for m in list(bpy.data.materials):
        bpy.data.materials.remove(m)
    C.HGT[0] = RANGE
    C.WEAR[0] = WEARS.get(name)
    b = B()
    h, r = fn(b)
    spec = None
    if cut:
        spec = {k: v for k, v in INSIDE[name].items() if k not in ("fn", "cut_size", "out_centre")}
        if spec.get("replace"):
            # the cave: the inside is its own model (no boolean cut of the outside)
            for ob in list(b.root.children_recursive):
                bpy.data.objects.remove(ob, do_unlink=True)
            b.glow.clear()
        else:
            cut_building(b, spec)
        INSIDE[name]["fn"](b, spec)
        spec["blocks"] = b.blocks
        spec["lamps"] = b.lamps
    shift = INSIDE.get(name, {}).get("centre")
    if not cut and INSIDE.get(name, {}).get("out_centre"):
        shift = INSIDE[name]["out_centre"]
    if shift:
        # a piece laid out round another origin (the cave's slot mouth): its footprint centre goes to 0, 0
        # (cut_dy: the cutaway stands higher in its picture, the game sets it as much lower: floors below the ground)
        b.root.location = (-shift[0], -shift[1], -INSIDE[name].get("cut_dy" if cut else "out_dy", 0.0))
    bpy.context.view_layer.update()
    # cell: room for the footprint diagonal and the height
    span = (fw + fd) * 0.7071 + 4.0
    cw = int(math.ceil(span / MPP))
    ch = int(math.ceil((h * math.cos(math.radians(PITCH)) + (fw + fd) * 0.7071 * math.sin(math.radians(PITCH)) + 4.0) / MPP))
    anchor_px = int(math.ceil(((fw + fd) * 0.3536 * math.sin(math.radians(PITCH)) + 2.0) / MPP))
    corner_camera(cw, ch, anchor_px)
    a, col, nv, hh = C.render_frame(sc, tmp)
    if CLOSE_ONLY[0]:
        return CLOSE_ONLY[0](name + ("_cut" if cut else ""), a, col, nv, hh, ao_pass(b, sc, tmp), cw, ch, anchor_px)
    saved = swap_pass(b, True)
    C.set_mode(0)
    sc.render.filepath = tmp
    bpy.ops.render.render(write_still=True)
    g = C.read_exr(tmp)
    restore(saved)
    glow = g[..., 0] / np.maximum(a, 1e-6)
    kinds = None
    if cut and getattr(b, "kinds", None):
        # living and mineral things that glow in their own way (the cave's fungus green, its crystals blue): a mask of
        # each, for the tool that paints the cave's glow (game tools/pack_cave_cut.py)
        saved = kind_pass(b)
        sc.render.filepath = tmp
        bpy.ops.render.render(write_still=True)
        kinds = C.read_exr(tmp)[..., :3] / np.maximum(a, 1e-6)[..., None]
        restore(saved)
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
    if cut and not spec.get("top"):
        return {"name": name + "_cut", "base": name, "col": rgba[y0:y1, x0:x1], "nh": nh[y0:y1, x0:x1],
                "anchor": [cw / 2.0 - x0, ch - anchor_px - y0], "h": h, "r": 0.0, "mech": ["interior"], "edge": edge,
                "top": None, "top_n": 0, "fw": fw, "fd": fd, "spec": spec}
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
    # (read_exr already gives north, +Y, at the top: turning it over here stood every shadow card on its head until 01-01)
    if cut:
        # a cutaway that casts its walls into the height buffer (the cave: the torch is shadowed by its rock)
        return {"name": name + "_cut", "base": name, "col": rgba[y0:y1, x0:x1], "nh": nh[y0:y1, x0:x1],
                "anchor": [cw / 2.0 - x0, ch - anchor_px - y0], "h": h, "r": 0.0, "mech": ["interior"], "edge": edge,
                "top": hbimg, "top_n": n, "fw": fw, "fd": fd, "spec": spec,
                "kinds": None if kinds is None else (np.clip(C.box(kinds, a), 0, 1) * 255 + 0.5).astype(np.uint8)[y0:y1, x0:x1]}
    return {"name": name, "col": rgba[y0:y1, x0:x1], "nh": nh[y0:y1, x0:x1],
            "anchor": [cw / 2.0 - x0, ch - anchor_px - y0], "h": h, "r": r, "mech": mech, "edge": edge,
            "top": hbimg, "top_n": n, "fw": fw, "fd": fd}


def existing(out, skip):
    """Cells already in the atlases that this run does not rebuild (so a partial run keeps the rest)."""
    jp = os.path.join(out, "town_pieces.json")
    if not os.path.exists(jp):
        return []
    lib = json.load(open(jp))
    imgs = {}
    cells = []
    for name, d in lib["pieces"].items():
        if name in skip:
            continue
        at = d["atlas"]
        if at not in imgs:
            a = lib["atlases"][at]
            imgs[at] = (np.asarray(Image.open(os.path.join(out, os.path.basename(a["col"])))),
                        np.asarray(Image.open(os.path.join(out, os.path.basename(a["nh"])))))
        px, py, w, h = d["rect"]
        cells.append({"name": name, "old": d, "col": imgs[at][0][py:py + h, px:px + w].copy(),
                      "nh": imgs[at][1][py:py + h, px:px + w].copy(), "cutcell": at == "town_cut"})
    return cells


def _atlas(cells):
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
    for c in cells:
        h, w = c["col"].shape[:2]
        px, py = pos[c["name"]]
        col_img[py:py + h, px:px + w] = c["col"]
        nh_img[py:py + h, px:px + w] = c["nh"]
    return pos, col_img, nh_img, W, H


def pack(cells, out):
    os.makedirs(os.path.join(out, "top"), exist_ok=True)
    cells = cells + existing(out, {c["name"] for c in cells})
    pieces = {}
    atlases = {}
    for at, group in (("town", [c for c in cells if not c.get("cutcell", "base" in c)]),
                      ("town_cut", [c for c in cells if c.get("cutcell", "base" in c)])):
        if not group:
            continue
        pos, col_img, nh_img, W, H = _atlas(group)
        stem = "town_col.png" if at == "town" else "town_cut_col.png"
        stem2 = "town_nh.png" if at == "town" else "town_cut_nh.png"
        col_img, nh_img = _atlas_bleed()(col_img, nh_img)
        Image.fromarray(col_img).save(os.path.join(out, stem))
        Image.fromarray(nh_img).save(os.path.join(out, stem2))
        atlases[at] = {"col": "res://pixel/town/" + stem, "nh": "res://pixel/town/" + stem2, "size": [W, H]}
        print("atlas", at, W, "x", H)
        for c in group:
            h, w = c["col"].shape[:2]
            px, py = pos[c["name"]]
            if "old" in c:
                d = dict(c["old"])
                d["rect"] = [px, py, w, h]
                d["atlas"] = at
                pieces[c["name"]] = d
                continue
            if c["top"] is not None:
                Image.fromarray(c["top"]).save(os.path.join(out, "top", c["name"] + "_hb.png"))
            d = {
                "kind": "building" if "building" in c["mech"] else ("interior" if "interior" in c["mech"] else "prop"),
                "biomes": ["any"], "tech": "frontier", "wear": "worn",
                "mechanics": c["mech"], "sway": 0.0, "size_m": [round(w * MPP, 2), round(h * MPP, 2)], "height_m": RANGE,
                "real_height_m": round(c["h"], 2), "footprint_r": c["r"], "footprint_m": [c["fw"], c["fd"]],
                "tint_slots": ["faction"], "states": {}, "m_per_px": MPP, "glow": True,
                "anchor": [round(float(c["anchor"][0]), 1), round(float(c["anchor"][1]), 1)],
                "source": "blender 5.3.1: blender/pixel_town/town.py", "atlas": at, "rect": [px, py, w, h]}
            if c["top"] is not None:
                d["top"] = {"img": "res://pixel/town/top/%s_hb.png" % c["name"], "range": RANGE,
                            "size": [c["top_n"] * TOP_MPP, c["top_n"] * TOP_MPP]}
            else:
                d["cut_of"] = c["base"]
            pieces[c["name"]] = d
    # a building with a cutaway carries its walk-in plan (walls, doors, furniture blocks, indoor lamps, spots)
    fresh = {c["base"] for c in cells if "spec" in c}
    for c in cells:
        if "spec" in c:
            pieces[c["base"]]["inside"] = dict(c["spec"], cut=c["name"])
        elif "old" in c and c["name"] + "_cut" in pieces and "inside" in c["old"] and c["name"] not in fresh:
            pieces[c["name"]]["inside"] = c["old"]["inside"]       # (a cutaway packed in this run wins over the kept plan)
    lib = {"version": 1, "m_per_px": MPP, "atlases": atlases, "pieces": dict(sorted(pieces.items()))}
    with open(os.path.join(out, "town_pieces.json"), "w") as fh:
        json.dump(lib, fh, indent=1)


def save_cell(c, d):
    """PC run: one rendered cell as numpy (no Pillow in the PC's Blender)."""
    meta = {k: v for k, v in c.items() if k not in ("col", "nh", "top", "kinds")}
    np.savez_compressed(os.path.join(d, c["name"] + ".npz"), col=c["col"], nh=c["nh"],
                        top=c["top"] if c["top"] is not None else np.zeros((0, 0, 4), np.uint8),
                        kinds=c["kinds"] if c.get("kinds") is not None else np.zeros((0, 0, 3), np.uint8),
                        meta=np.frombuffer(json.dumps(meta).encode(), np.uint8))


def load_cell(path):
    z = np.load(path)
    c = json.loads(bytes(z["meta"]).decode())
    c["col"] = z["col"]
    c["nh"] = z["nh"]
    c["top"] = z["top"] if z["top"].size else None
    return c


def main():
    """town.py <out> [kinds]                render (cloud bpy) and pack into <out>
    town.py <cells dir> [kinds] --cells     render only, one .npz per piece (Grigor's PC, GPU)
    town.py <out> --pack-cells <cells dir>   pack .npz cells from the PC into <out> (cloud, no render)"""
    args = C.script_args()
    if "--pack-cells" in args:
        d = args[args.index("--pack-cells") + 1]
        cells = [load_cell(os.path.join(d, f)) for f in sorted(os.listdir(d)) if f.endswith(".npz")]
        for c in cells:
            print("cell", c["name"], c["col"].shape[1], "x", c["col"].shape[0])
        pack(cells, args[0])
        return
    cells_mode = "--cells" in args
    args = [a for a in args if a != "--cells"]
    out = args[0] if args else "/tmp/town"
    only = args[1].split(",") if len(args) > 1 else list(KINDS) + [k + "_cut" for k in INSIDE]
    os.makedirs(out, exist_ok=True)
    C.SS = SS
    sc = C.reset()
    C.use_gpu(sc)
    tmp = os.path.join(out, "_frame.exr") if cells_mode else "/tmp/town_frame.exr"
    cells = []
    for name in only:
        cut = name.endswith("_cut")
        c = build_one(name[:-4] if cut else name, sc, tmp, cut=cut)
        print(name, c["col"].shape[1], "x", c["col"].shape[0], "edge", c["edge"], flush=True)
        if cells_mode:
            save_cell(c, out)
            continue
        cells.append(c)
        Image.fromarray(c["col"]).save(os.path.join(out, "_prev_" + name + ".png"))
    if not cells_mode:
        pack(cells, out)


if __name__ == "__main__":
    main()
