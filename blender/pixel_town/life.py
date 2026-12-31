"""V3 world round 9: the settlement life kit. Small props that make Halden (and every outpost after it) look lived
in: fuel barrels, gas bottles, a cargo pallet, a fuel bowser, a water trough, a signpost, a scrap pile, a generator,
cable drums, a shade sail over a table, a comms whip, outdoor lockers, a hand cart, a wash line.

Same passes, camera and atlas as the town kit (town.py): colour, normal, height, glow, AO, top-down height card.
Real sizes (a barrel is 0.9 m, a door 2.2 m). Built in game axes: x east, y north, fronts face south (the camera).

    blender -b --python life.py -- <cells dir> town_barrels,town_gascyl,... --cells      (Grigor's PC)
    python3 blender/pixel_town/life.py <copy of pixel/town> --pack-cells <staged cells>    (cloud: pack)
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
STEEL, GRAPHITE, RUST, AMBER, RED, WOOD, CLOTH, ALLOY, OCHRE = (T.STEEL, T.GRAPHITE, T.RUST, T.AMBER, T.RED, T.WOOD,
                                                              T.CLOTH, T.ALLOY, T.OCHRE)
CONC = (0.45, 0.44, 0.41)


def _barrel(b, x, y, z, col, rng, tipped=False, rot=0.0):
    m = b.m("barrel%d" % int(col[0] * 100), col)
    band = b.m("barrelband", (col[0] * 0.75, col[1] * 0.75, col[2] * 0.75))
    if tipped:
        ob = b.cyl((x, y, z + 0.3), 0.3, 0.88, m, segs=16, axis="X")
        ob.rotation_euler = (0, math.pi / 2, rot)
        for dx in (-0.3, 0.3):
            o2 = b.cyl((x + math.cos(rot) * dx, y + math.sin(rot) * dx, z + 0.3), 0.31, 0.05, band, segs=16, axis="X")
            o2.rotation_euler = (0, math.pi / 2, rot)
        return
    b.cyl((x, y, z + 0.44), 0.3, 0.88, m, segs=16)
    for dz in (0.22, 0.66):
        b.cyl((x, y, z + dz), 0.31, 0.05, band, segs=16)
    b.cyl((x + 0.12, y - 0.05, z + 0.89), 0.05, 0.03, b.m("bung", GRAPHITE), segs=8)


def k_barrels(b):
    """Fuel and water barrels on a pallet, one tipped over beside it, a rust stain."""
    rng = random.Random(3)
    b.box((0, 0, 0.07), (2.0, 1.3, 0.14), b.m("pallet", WOOD))
    for i, (x, y) in enumerate(((-0.6, -0.3), (0.05, -0.3), (0.7, -0.3), (-0.3, 0.35), (0.4, 0.35))):
        _barrel(b, x, y, 0.14, ((0.62, 0.20, 0.14), (0.24, 0.36, 0.52), (0.62, 0.20, 0.14), (0.50, 0.50, 0.46),
                                (0.24, 0.36, 0.52))[i], rng)
    _barrel(b, 1.7, -0.6, 0.0, (0.62, 0.20, 0.14), rng, tipped=True, rot=0.5)
    b.cyl((1.3, -0.9, 0.006), 0.6, 0.004, b.m("stain", (0.30, 0.22, 0.17)), segs=16)
    return 1.3, 1.3


def k_gascyl(b):
    """A cage of gas bottles (welding, oxygen) chained to a rail."""
    st = b.m("cage", STEEL)
    b.box((0, 0, 0.05), (1.6, 0.7, 0.1), b.m("slab", CONC))
    for x in (-0.78, 0.78):
        b.line((x, -0.33, 0.1), (x, -0.33, 1.6), 0.025, st)
        b.line((x, 0.33, 0.1), (x, 0.33, 1.6), 0.025, st)
    b.line((-0.78, -0.33, 1.1), (0.78, -0.33, 1.1), 0.02, st)
    b.line((-0.78, -0.33, 1.6), (0.78, -0.33, 1.6), 0.02, st)
    b.line((-0.78, 0.33, 1.6), (0.78, 0.33, 1.6), 0.02, st)
    cols = [(0.20, 0.42, 0.30), (0.20, 0.42, 0.30), (0.70, 0.56, 0.20), (0.62, 0.20, 0.14), (0.20, 0.42, 0.30)]
    for i, x in enumerate((-0.56, -0.28, 0.0, 0.28, 0.56)):
        m = b.m("bottle%d" % i, cols[i])
        b.cyl((x, 0.0, 0.1 + 0.65), 0.12, 1.3, m, segs=12)
        b.dome((x, 0.0, 1.4), 0.12, 0.1, m, segs=12)
        b.cyl((x, 0.0, 1.52), 0.04, 0.1, b.m("valve", ALLOY), segs=8)
    return 1.7, 0.9


def k_pallet(b):
    """A cargo pallet under a net: sacks, a crate, a drum, strapped down."""
    b.box((0, 0, 0.07), (1.6, 1.2, 0.14), b.m("pallet", WOOD))
    sack = b.m("sack", (0.66, 0.58, 0.44))
    for i, (x, y, z) in enumerate(((-0.4, -0.25, 0.3), (0.35, -0.25, 0.3), (-0.4, 0.3, 0.3), (0.0, 0.0, 0.62))):
        ob = b.box((x, y, z), (0.72, 0.5, 0.32), sack, rot=0.1 * i)
        ob.scale = (0.72, 0.5, 0.32)
    b.box((0.45, 0.32, 0.45), (0.6, 0.5, 0.6), b.m("crate1", (0.43, 0.44, 0.38)))
    net = b.m("net", (0.22, 0.22, 0.20))
    for x in (-0.6, -0.2, 0.2, 0.6):
        b.line((x, -0.62, 0.14), (x * 0.6, 0.0, 0.92), 0.012, net)
        b.line((x * 0.6, 0.0, 0.92), (x, 0.62, 0.14), 0.012, net)
    return 1.0, 0.9


def _dented(b, m, x0, x1, r, z, dents, segs=28, rings=22, round_=0.2):
    """A lying tank with rounded ends and real dents: (x, angle, width, depth) each, angle 0 = up, + = towards y-."""
    vs, fs = [], []
    for j in range(rings + 1):
        t = j / rings
        x = x0 + (x1 - x0) * t
        e = min(1.0, min(x - x0, x1 - x) / round_)
        rr = r * math.sqrt(max(0.0, 1.0 - (1.0 - e) ** 2)) * 0.45 + r * 0.55 * min(1.0, e * 6)
        for i in range(segs):
            an = i / segs * math.tau
            q = rr
            for (dx, da, w, dep) in dents:
                u = math.hypot(x - dx, ((an - da + math.pi) % math.tau - math.pi) * r) / w
                if u < 1.0:
                    q -= dep * (1.0 - u * u) ** 2
            vs.append((x, -math.sin(an) * q, z + math.cos(an) * q))
    for j in range(rings):
        for i in range(segs):
            k = (i + 1) % segs
            fs.append((j * segs + i, j * segs + k, (j + 1) * segs + k, (j + 1) * segs + i))
    me = bpy.data.meshes.new("tank")
    me.from_pydata(vs, [], fs)
    me.polygons.foreach_set("use_smooth", [True] * len(fs))
    ob = bpy.data.objects.new("tank", me)
    bpy.context.collection.objects.link(ob)
    bpy.context.view_layer.objects.active = ob
    ob.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    ob.data.materials.append(m)
    C.attach(ob, b.root)
    return ob


def k_bowser(b):
    """An old fuel bowser: a dented red tank with a patched side, a tyre gone soft, bent guards, a hose thrown over it,
    a strapped can and a rag. (Grigor on the clean one: "Too clean and perfect.")"""
    tank = b.m("bowser", (0.62, 0.20, 0.15))
    dark, gra = b.m("band", (0.34, 0.14, 0.12)), b.m("chassis", GRAPHITE)
    _dented(b, tank, -1.45, 1.42, 0.62, 1.02, ((-0.75, 1.1, 0.42, 0.13), (0.85, 0.75, 0.30, 0.09), (0.2, 0.15, 0.5, 0.07), (-1.35, 1.6, 0.4, 0.12)))
    for x in (-0.98, 0.02, 1.02):                                     # straps, one replaced by another colour
        b.cyl((x, 0, 1.02), 0.645, 0.07, b.m("strap", STEEL) if x > 1 else dark, segs=28, axis="X")
    # the patched side: a plate of another paint, bolted on a little crooked
    p = b.tilt_box((0.52, -0.60, 1.06), (0.62, 0.05, 0.42), b.m("patch", (0.56, 0.55, 0.47)), rx=0.0)
    p.rotation_euler = (-0.12, 0.09, 0)
    # what is left of the warning band
    for x, w, z in ((-0.55, 0.42, 0.90), (-0.22, 0.14, 0.91)):
        q = b.box((x, -0.615, z), (w, 0.03, 0.20), b.m("hazard", (0.78, 0.62, 0.26)))
        q.rotation_euler = (0.18, 0, 0)
    for y in (-0.4, 0.4):
        b.box((0.0, y, 0.40), (2.5, 0.10, 0.13), gra)
    for x in (-1.1, 0.0, 1.1):
        b.box((x, 0, 0.42), (0.10, 0.95, 0.10), gra)
    tyre, hub = b.m("tyre", (0.15, 0.14, 0.13)), b.m("hub", (0.50, 0.36, 0.26))
    for y in (-0.66, 0.66):
        b.cyl((0.25, y, 0.37), 0.38, 0.22, tyre, segs=18, axis="Y")
        b.cyl((0.25, y * 1.04, 0.37), 0.18, 0.23, hub, segs=10, axis="Y")
        b.cyl((0.25, y, 0.10), 0.27, 0.27, tyre, segs=14, axis="Y").scale = (1.0, 0.36, 1.0)      # soft: it spreads on the ground
        for k, (dx, dz, ry) in enumerate(((-0.40, 0.70, -0.75), (0.02, 0.84, 0.05), (0.42, 0.66, 0.95 if y < 0 else 0.75))):
            g = b.box((0.25 + dx, y, dz), (0.42, 0.26, 0.04), gra)
            g.rotation_euler = (0, ry, 0)
    b.line((-1.25, 0.32, 0.42), (-2.2, 0, 0.40), 0.05, gra)
    b.line((-1.25, -0.32, 0.42), (-2.2, 0, 0.40), 0.05, gra)
    b.line((-2.2, 0, 0.40), (-2.42, 0, 0.36), 0.06, b.m("eye", STEEL))
    b.line((-2.05, 0, 0.44), (-2.05, 0, 0.0), 0.04, b.m("stand", STEEL))
    b.box((-2.05, 0, 0.03), (0.30, 0.26, 0.06), b.m("chock", WOOD))
    # hatch with its lid off centre, a filler neck, a ladder of three rungs at the back
    b.cyl((0.42, 0, 1.63), 0.20, 0.12, b.m("neck", STEEL), segs=14)
    ld = b.cyl((0.47, 0.03, 1.71), 0.23, 0.05, b.m("lid", (0.42, 0.40, 0.36)), segs=14)
    ld.rotation_euler = (0.10, -0.12, 0)
    # the hose: thrown over the tank, a loop hanging down the near side and the end on the ground
    hose = b.m("hose", (0.17, 0.17, 0.17))
    pts = []
    for i in range(17):
        an = -0.5 + i / 16 * 2.35
        pts.append((-0.32 - 0.20 * math.sin(i * 0.35), -math.sin(an) * 0.68, 1.02 + math.cos(an) * 0.68))
    pts += [(-0.62, -0.74, 0.55), (-0.80, -0.86, 0.22), (-1.05, -1.0, 0.05), (-1.45, -1.05, 0.05), (-1.70, -0.90, 0.05)]
    for a, c in zip(pts, pts[1:]):
        b.line(a, c, 0.045, hose, segs=7)
    b.line(pts[-1], (-1.88, -0.80, 0.07), 0.06, b.m("nozzle", (0.70, 0.56, 0.26)))
    # a spare can strapped to the back frame, a rag on the hatch side
    b.box((1.62, -0.28, 0.72), (0.20, 0.40, 0.52), b.m("can", (0.36, 0.40, 0.30)))
    b.box((1.62, -0.28, 0.44), (0.30, 0.52, 0.05), gra)
    b.line((1.62, -0.36, 1.0), (1.62, -0.20, 1.0), 0.03, gra)
    rag = b.box((-1.02, -0.36, 1.50), (0.34, 0.36, 0.04), b.m("rag", (0.66, 0.60, 0.48)), rot=0.3)
    rag.rotation_euler = (0.72, 0.0, 0.25)
    # what it has lost: a dark stain and a drip pan
    b.cyl((-0.35, -0.35, 0.004), 0.42, 0.004, b.m("stainglow", (0.30, 0.20, 0.15)), segs=18)
    return 1.8, 1.7


def k_trough(b):
    """A water trough for pack animals and people, a hand pump on a pipe, wet ground round it."""
    for i, (x, y, r) in enumerate(((1.15, -0.05, .55), (0.55, -0.45, .42), (1.55, -0.35, .30), (-0.35, -0.52, .26), (1.05, -0.62, .24), (-0.95, -0.46, .16))):
        b.cyl((x, y, 0.004 + i * .0002), r, 0.006, b.m("wetground", (0.42, 0.30, 0.22)), segs=14)      # where it spills, by the pump
    b.box((0, 0, 0.35), (2.2, 0.7, 0.7), b.m("trough", (0.46, 0.47, 0.46)))
    b.box((0, 0, 0.68), (2.0, 0.5, 0.04), b.m("water", (0.20, 0.36, 0.40)))
    st = b.m("pump", (0.24, 0.40, 0.34))
    b.cyl((1.35, 0.25, 0.6), 0.08, 1.2, st, segs=10)
    b.box((1.35, 0.25, 1.25), (0.22, 0.22, 0.3), st)
    b.line((1.35, 0.25, 1.35), (0.9, 0.25, 1.5), 0.025, st)
    b.line((1.35, 0.12, 1.15), (1.15, 0.0, 0.95), 0.03, st)
    return 1.5, 1.3


def k_sign(b):
    """A signpost: three boards pointing the ways out of town (pad, cave, creek), a lamp on top."""
    b.cyl((0, 0, 1.6), 0.07, 3.2, b.m("post", WOOD), segs=8)
    board = b.m("board", (0.74, 0.66, 0.50))
    paint = b.m("signpaint", (0.20, 0.20, 0.22))
    for (z, ang, w) in ((2.6, -0.6, 1.3), (2.2, 2.4, 1.1), (1.8, 0.9, 1.2)):
        cx, cy = math.cos(ang) * w * 0.45, math.sin(ang) * w * 0.45
        b.box((cx, cy, z), (w, 0.05, 0.26), board, rot=ang)
        b.box((cx * 1.02, cy * 1.02 - 0.01, z), (w * 0.7, 0.052, 0.06), paint, rot=ang)
    b.box((0, 0, 3.25), (0.18, 0.18, 0.12), b.m("lamp_house", GRAPHITE))
    b.box((0, 0, 3.17), (0.12, 0.12, 0.04), b.m("lampglow", AMBER), glow=True)
    return 3.4, 0.8


def k_junk(b):
    """A scrap pile from old ships: hull plates leaning, a thruster bell on its side, pipes, a seat, a cable tangle."""
    rng = random.Random(9)
    hull = b.m("hullscrap", (0.58, 0.58, 0.54))
    rustm = b.m("rust", RUST)
    for i in range(5):
        ob = b.box((rng.uniform(-1.2, 1.2), rng.uniform(-0.5, 0.6), 0.5), (rng.uniform(0.9, 1.6), 0.06, rng.uniform(0.8, 1.2)),
                   hull if i % 2 else rustm, rot=rng.uniform(-0.6, 0.6))
        ob.rotation_euler = (rng.uniform(-0.5, 0.5), rng.uniform(-0.3, 0.3), rng.uniform(-0.6, 0.6))
    bell = b.m("bell", (0.30, 0.29, 0.30))
    bpy.ops.mesh.primitive_cone_add(vertices=20, radius1=0.6, radius2=0.28, depth=1.0, location=(0.9, -0.6, 0.55))
    ob = bpy.context.object
    ob.rotation_euler = (0, math.radians(80), 0.4)
    ob.data.materials.append(bell)
    C.attach(ob, b.root)
    for i in range(6):
        a = (rng.uniform(-1.4, 1.4), rng.uniform(-0.8, 0.8), 0.06)
        c = (a[0] + rng.uniform(-1.2, 1.2), a[1] + rng.uniform(-0.5, 0.5), rng.uniform(0.06, 0.5))
        b.line(a, c, rng.uniform(0.03, 0.07), b.m("pipe", STEEL) if i % 2 else rustm)
    b.box((-1.1, -0.7, 0.35), (0.55, 0.55, 0.12), b.m("seat", (0.30, 0.24, 0.20)), rot=0.7)
    b.box((-1.2, -0.45, 0.6), (0.5, 0.1, 0.55), b.m("seat", (0.30, 0.24, 0.20)), rot=0.7)
    return 1.4, 1.6


def k_genset(b):
    """A generator on skids: a boxy hood with vents, an exhaust stack, a lit control panel, a fuel can, cables out."""
    b.box((0, 0, 0.08), (2.2, 1.0, 0.16), b.m("skid", GRAPHITE))
    hood = b.m("genhood", (0.86, 0.72, 0.24))
    b.box((0, 0, 0.75), (2.0, 0.95, 1.2), hood)
    for x in (-0.6, -0.3, 0.0, 0.3):
        b.box((x, -0.48, 0.8), (0.18, 0.02, 0.7), b.m("vent", (0.30, 0.28, 0.24)))
    b.box((0.75, -0.48, 0.95), (0.35, 0.02, 0.3), b.m("panelglow", (0.40, 0.85, 0.55)), glow=True)
    b.cyl((-0.8, 0.25, 1.65), 0.08, 0.7, b.m("exhaust", (0.22, 0.21, 0.20)), segs=10)
    b.box((1.25, -0.2, 0.25), (0.3, 0.2, 0.42), b.m("jerry", (0.62, 0.20, 0.14)))
    b.line((1.0, 0.45, 0.3), (2.0, 0.9, 0.02), 0.03, b.m("cable", (0.12, 0.12, 0.12)))
    return 2.0, 1.2


def k_drums(b):
    """Two big cable drums, one on its side, a coil of cable unrolled across the ground."""
    wood = b.m("drumwood", (0.56, 0.44, 0.30))
    cable = b.m("cable", (0.12, 0.12, 0.12))
    for (x, y, rot) in ((-0.5, 0.1, 0.2),):
        ob = b.cyl((x, y, 0.75), 0.75, 0.08, wood, segs=24, axis="Y")
        ob.location = (x - 0.45, y, 0.75)
        ob.rotation_euler = (math.pi / 2, 0, math.pi / 2 + rot)
        ob = b.cyl((x + 0.45, y, 0.75), 0.75, 0.08, wood, segs=24, axis="Y")
        ob.rotation_euler = (math.pi / 2, 0, math.pi / 2 + rot)
        ob = b.cyl((x, y, 0.75), 0.5, 0.84, cable, segs=20, axis="X")
        ob.rotation_euler = (0, math.pi / 2, rot)
    b.cyl((1.0, -0.4, 0.06), 0.65, 0.12, wood, segs=24)
    b.cyl((1.0, -0.4, 0.3), 0.45, 0.4, cable, segs=20)
    b.cyl((1.0, -0.4, 0.54), 0.65, 0.08, wood, segs=24)
    b.line((-0.5, -0.4, 0.25), (-1.5, -1.0, 0.03), 0.04, cable)
    return 1.6, 1.3


def k_shade(b):
    """A shade sail on four poles over a table with crates for seats: where people sit out the noon."""
    st = b.m("pole", STEEL)
    for (x, y, h) in ((-1.8, -1.4, 2.6), (1.8, -1.4, 2.3), (1.8, 1.4, 2.9), (-1.8, 1.4, 2.5)):
        b.line((x, y, 0), (x, y, h), 0.04, st)
    sail = b.m("sail", (0.80, 0.66, 0.44), back=(0.62, 0.50, 0.33))
    ob = b.tilt_box((0, 0, 2.55), (3.8, 3.0, 0.03), sail, rx=math.radians(-5))
    ob.rotation_euler = (math.radians(-5), math.radians(3), 0)
    b.box((0, 0, 0.75), (1.6, 0.8, 0.06), b.m("tabletop", WOOD))
    for (x, y) in ((-0.7, -0.3), (0.7, -0.3), (-0.7, 0.3), (0.7, 0.3)):
        b.line((x, y, 0), (x, y, 0.72), 0.03, st)
    for (x, y) in ((-1.2, 0.0), (1.2, 0.1), (0.0, -0.75), (0.2, 0.8)):
        b.box((x, y, 0.22), (0.45, 0.45, 0.44), b.m("crate0", (0.55, 0.55, 0.48)), rot=0.3 * x)
    b.cyl((0.3, 0.1, 0.84), 0.05, 0.12, b.m("mug", (0.70, 0.30, 0.20)), segs=10)
    b.box((-0.3, -0.1, 0.8), (0.3, 0.22, 0.04), b.m("cards", (0.85, 0.82, 0.74)), rot=0.4)
    return 2.9, 2.2


def k_whip(b):
    """A small comms whip on a tripod with a red tip light and a box of electronics."""
    st = b.m("tripod", STEEL)
    for k in range(3):
        a = k * 2.094 + 0.3
        b.line((math.cos(a) * 0.7, math.sin(a) * 0.7, 0), (0, 0, 1.4), 0.03, st)
    b.line((0, 0, 1.4), (0, 0, 6.5), 0.025, b.m("whip", (0.20, 0.20, 0.22)))
    b.box((0, 0, 6.55), (0.08, 0.08, 0.08), b.m("beacon", RED), glow=True)
    b.box((0, -0.15, 1.1), (0.45, 0.25, 0.4), b.m("ebox", (0.66, 0.66, 0.62)))
    b.box((0.12, -0.28, 1.15), (0.08, 0.02, 0.05), b.m("eled", (0.40, 0.95, 0.60)), glow=True)
    return 6.7, 0.8


def k_lockers(b):
    """A row of four outdoor storage lockers on a slab, numbers stencilled, one door ajar."""
    b.box((0, 0, 0.06), (3.8, 0.9, 0.12), b.m("slab", CONC))
    cols = [(0.36, 0.44, 0.40), (0.36, 0.44, 0.40), (0.62, 0.62, 0.58), (0.36, 0.44, 0.40)]
    for i, x in enumerate((-1.35, -0.45, 0.45, 1.35)):
        m = b.m("locker%d" % i, cols[i])
        b.box((x, 0.05, 1.12), (0.86, 0.7, 2.0), m)
        b.box((x - 0.25, -0.31, 1.7), (0.18, 0.02, 0.2), b.m("stencil", (0.90, 0.86, 0.76)))
        b.box((x + 0.3, -0.31, 1.1), (0.04, 0.03, 0.2), b.m("handle", GRAPHITE))
    ob = b.box((0.45 + 0.38, -0.55, 1.12), (0.04, 0.8, 1.9), b.m("locker2", cols[2]), rot=0.0)
    ob.rotation_euler = (0, 0, math.radians(-60))
    b.box((-1.9, -0.55, 0.3), (0.4, 0.3, 0.5), b.m("bin", (0.30, 0.30, 0.30)))
    return 2.2, 2.0


def k_cart(b):
    """A two-wheeled hand cart with a load of tools and a jerrycan, handles down on the ground."""
    wood = b.m("cartwood", WOOD)
    b.tilt_box((0, 0, 0.55), (1.4, 0.9, 0.08), wood, rx=0.0)
    for y in (-0.45, 0.45):
        b.box((0, y, 0.7), (1.4, 0.04, 0.3), wood)
        b.cyl((0.1, y * 1.15, 0.38), 0.38, 0.06, b.m("wheel", (0.22, 0.20, 0.18)), segs=16, axis="Y")
    for y in (-0.35, 0.35):
        b.line((-0.7, y, 0.55), (-1.6, y, 0.05), 0.03, wood)
    b.box((0.3, 0.1, 0.78), (0.3, 0.2, 0.42), b.m("jerry", (0.62, 0.20, 0.14)))
    b.line((-0.3, -0.2, 0.62), (0.5, -0.3, 0.9), 0.025, b.m("shovel", STEEL))
    b.box((-0.2, 0.2, 0.68), (0.5, 0.35, 0.18), b.m("toolbox", (0.70, 0.22, 0.16)))
    return 1.0, 1.0


def k_washline(b):
    """A wash line between two poles: shirts, a blanket, work trousers drying in the wind."""
    st = b.m("pole", WOOD)
    b.line((-2.4, 0, 0), (-2.4, 0, 2.0), 0.04, st)
    b.line((2.4, 0, 0), (2.4, 0, 2.0), 0.04, st)
    b.line((-2.4, 0, 1.9), (2.4, 0, 1.82), 0.01, b.m("line", (0.80, 0.78, 0.72)))
    cols = [(0.30, 0.42, 0.62), (0.80, 0.78, 0.70), (0.62, 0.24, 0.18), (0.36, 0.38, 0.32), (0.86, 0.72, 0.24)]
    x = -2.0
    for i, (w, h) in enumerate(((0.6, 0.7), (1.2, 1.1), (0.5, 0.6), (0.45, 0.95), (0.55, 0.65))):
        ob = b.box((x + w / 2, 0, 1.86 - h / 2), (w, 0.02, h), b.m("cloth%d" % i, cols[i]), rot=0.0)
        ob.rotation_euler = (math.radians(8 + i * 3), 0, 0)
        x += w + 0.25
    b.box((2.0, -0.4, 0.22), (0.6, 0.45, 0.4), b.m("basket", (0.62, 0.52, 0.36)))
    return 2.1, 2.4


LIFE = {
    "town_barrels": (k_barrels, ["cover", "fuel", "loot"], 3.4, 1.8),
    "town_gascyl": (k_gascyl, ["cover", "hazard"], 1.6, 0.8),
    "town_pallet": (k_pallet, ["cover", "loot", "cargo"], 1.6, 1.3),
    "town_bowser": (k_bowser, ["fuel", "cover"], 4.8, 1.6),
    "town_trough": (k_trough, ["water"], 3.0, 1.6),
    "town_sign": (k_sign, ["landmark", "light"], 1.8, 1.8),
    "town_junk": (k_junk, ["cover", "loot", "salvage"], 3.4, 2.2),
    "town_genset": (k_genset, ["power", "cover"], 2.4, 1.2),
    "town_drums": (k_drums, ["cover"], 3.2, 2.2),
    "town_shade": (k_shade, ["rest", "people"], 4.0, 3.2),
    "town_whip": (k_whip, ["comms", "landmark"], 1.6, 1.6),
    "town_lockers": (k_lockers, ["storage", "cover"], 4.2, 1.4),
    "town_cart": (k_cart, ["cargo"], 2.6, 1.2),
    "town_washline": (k_washline, ["people"], 5.0, 1.0),
}
T.KINDS.update(LIFE)
T.WEARS["town_bowser"] = dict(rust=0.95, dust=0.6, streak=0.9, fade=0.6, seed=4)
for _i, (_k, _r) in enumerate((("barrels", .9), ("gascyl", .7), ("genset", .9), ("lockers", .9), ("drums", .5), ("trough", .9), ("cart", .5), ("pallet", .2), ("sign", .3))):
    if "town_" + _k in LIFE:
        T.WEARS["town_" + _k] = dict(rust=_r, dust=0.5, streak=0.8, fade=0.55, seed=11 + _i, splash=0.5)


if __name__ == "__main__":
    T.main()
