"""V3 phase 2 round 7: the walk-in cave, as a building of rock (same passes and atlas as the town kit, town.py).

Outside (town_cave): a sandstone butte, 40 x 41 m and 13 m high, standing out of the north valley floor east of Halden.
Its south face looks at the camera (fixed-camera rule: design for 45 degrees, a cave mouth must face the view), and a
slot canyon runs into it from the south to the cave mouth, a dark arch at the slot's end.

Inside (town_cave_cut): the cutaway, like the rooms: every rock above 3.5 m is taken away, and on the camera side of
each passage the rock is cut down to a low stub, so the cave reads as a plan in section (cut rock = dark caps). An
entrance tunnel, a main chamber with a still pool, stalagmites and a column, glowing fungus on the walls, a side
passage to a back chamber of blue crystals, and a pit (a drop) in its floor.

The layout is a list of shapes (SHAPES / BLOCKS). The same list goes into the piece's "inside" spec, so the game walks
on exactly the floor the picture shows (valley_scatter reads it; no image needed).

    python3 blender/pixel_town/cave.py <out> [town_cave,town_cave_cut]          (cloud: render + pack)
    blender -b --python cave.py -- <cells dir> town_cave,town_cave_cut --cells   (PC)
"""
import math
import os
import random
import sys

import bpy
import numpy as np
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import town as T  # noqa: E402

C = T.C

# local metres: x east, y north, origin at the slot's mouth on the butte's south edge, ground 0
BODY = [-20.0, -0.5, 16.0, 39.0]      # the butte's footprint (rounded rect)
BODY_R = 6.0
TOP_H = 13.0
# the slot canyon runs in from the south-west, straight along the camera's view, so its floor and the dark mouth at
# its end are seen (a slot running north hides behind its own west wall from the 3/4 camera)
MOUTH = (1.0, 6.0)                                # the dark arch: the cave starts here
MOUTH_Y = MOUTH[1]
_D = (0.70711, 0.70711)                           # the slot's axis, pointing in (north-east)
SLOT = ["s", round(MOUTH[0] - _D[0] * 10.0, 3), round(MOUTH[1] - _D[1] * 10.0, 3),
        round(MOUTH[0] - _D[0] * 1.5, 3), round(MOUTH[1] - _D[1] * 1.5, 3), 1.5]
FLARE = ["s", round(SLOT[1] - 1.4, 3), round(SLOT[2] - 1.4, 3), round(SLOT[1] + 2.1, 3), round(SLOT[2] + 2.1, 3), 3.0]
SHAPES = [
    ["s", 1.0, 5.4, 0.0, 10.5, 1.5],              # entrance tunnel
    ["e", 1.0, 16.0, 7.0, 6.0],                   # main chamber
    ["s", -4.5, 18.5, -10.0, 25.0, 1.25],         # side passage
    ["c", -11.0, 29.0, 4.6],                      # back chamber
    ["s", 5.5, 13.0, 9.5, 9.0, 1.0],              # a short dead-end crawl east of the main chamber
]
BLOCKS = [
    ["c", 4.2, 18.4, 2.1],                        # the still pool
    ["c", -2.2, 20.0, 0.7],                       # the column
    ["c", -13.0, 31.6, 1.5],                      # the pit (a drop)
    ["c", 3.0, 11.6, 0.45],                       # stalagmites
    ["c", -4.0, 13.2, 0.4],
    # round 7b (Grigor 12-20 "too simple, too clean, the floor is very flat"): fallen boulders to pick a way round,
    # a pinch in the entrance tunnel, a squeeze in the side passage
    ["c", 1.35, 8.1, 0.45],
    ["c", -1.6, 12.7, 0.75],
    ["c", 6.3, 20.5, 0.6],
    ["c", -6.79, 22.14, 0.5],
    ["c", -14.4, 27.0, 0.8],
]
# floor levels (metres above the cave's base floor): the side passage climbs to a raised back chamber, a rock shelf
# by the column, a wet hollow by the crawl. "c" x, y, r, dy / "r" x0, y0, x1, y1, r, dy0, dy1 (a ramp). Soft 0.5 m edges.
LEVELS = [
    ["c", -11.0, 29.0, 4.9, 1.2],
    ["r", -4.5, 18.5, -10.0, 25.0, 1.7, 0.0, 1.2],
    ["c", -4.4, 21.6, 1.9, 0.6],
    ["c", 6.4, 13.4, 1.5, -0.3],
]


def floor_dy(X, Y):
    """the floor's height above the base floor at X, Y (same rule as valley_scatter.cave_floor_dy)"""
    up = np.zeros(np.shape(X))
    down = np.zeros(np.shape(X))
    for lv in LEVELS:
        if lv[0] == "c":
            d = np.hypot(X - lv[1], Y - lv[2])
            v = lv[4] * np.clip((lv[3] - d) / 0.5, 0, 1)
        else:
            ax, ay, bx, by, r = lv[1], lv[2], lv[3], lv[4], lv[5]
            vx, vy = bx - ax, by - ay
            t = np.clip(((X - ax) * vx + (Y - ay) * vy) / (vx * vx + vy * vy), 0, 1)
            d = np.hypot(X - (ax + vx * t), Y - (ay + vy * t))
            v = (lv[6] + (lv[7] - lv[6]) * t) * np.clip((r - d) / 0.5, 0, 1)
        up = np.maximum(up, v)
        down = np.minimum(down, v)
    return up + down
PIT = [-13.0, 31.6, 1.5, 3.5]                     # x, y, r, depth
BACK = 3.5
STUB = 0.9
MPP_G = 0.1                                       # grid step of the rock surfaces

SAND = (0.62, 0.46, 0.32)
STRATA = [(0.62, 0.46, 0.32), (0.66, 0.50, 0.35), (0.59, 0.44, 0.31), (0.69, 0.54, 0.38), (0.61, 0.45, 0.32)]
CAP = (0.15, 0.13, 0.14)
GLYPH = (0.62, 0.55, 1.00)
FLOOR = (0.36, 0.32, 0.29)
FUNGUS = (0.40, 0.95, 0.80)
CRYSTAL = (0.56, 0.74, 1.00)


def _shape_d(sh, X, Y):
    """signed distance (negative inside) of one shape on grid X, Y"""
    if sh[0] == "c":
        return np.hypot(X - sh[1], Y - sh[2]) - sh[3]
    if sh[0] == "e":
        return (np.hypot((X - sh[1]) / sh[3], (Y - sh[2]) / sh[4]) - 1.0) * min(sh[3], sh[4])
    ax, ay, bx, by, hw = sh[1:]
    dx, dy = bx - ax, by - ay
    t = np.clip(((X - ax) * dx + (Y - ay) * dy) / (dx * dx + dy * dy), 0, 1)
    return np.hypot(X - (ax + t * dx), Y - (ay + t * dy)) - hw


def _body_d(X, Y):
    x0, y0, x1, y1 = BODY
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    hx, hy = (x1 - x0) / 2 - BODY_R, (y1 - y0) / 2 - BODY_R
    qx = np.abs(X - cx) - hx
    qy = np.abs(Y - cy) - hy
    return np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0) - BODY_R


def _noise(X, Y, seed, f):
    rng = np.random.RandomState(seed)
    n = np.zeros_like(X)
    for k in range(4):
        a, b, p = rng.uniform(0, 6.28, 3)
        fx, fy = rng.uniform(0.6, 1.4, 2) * f * (2 ** k)
        n += np.sin(X * fx + a) * np.sin(Y * fy + b + p * 0.3) / (2 ** k)
    return n


def grid():
    xs = np.arange(BODY[0] - 0.5, BODY[2] + 0.5 + 1e-6, MPP_G)
    ys = np.arange(BODY[1] - 0.5, BODY[3] + 0.5 + 1e-6, MPP_G)
    return np.meshgrid(xs, ys)


def _mesh(b, X, Y, H, keep, mat_of, name):
    """a height grid as one mesh: a face per kept cell, its material from mat_of(face centre z, slope)"""
    ny, nx = H.shape
    idx = -np.ones((ny, nx), np.int64)
    vk = np.zeros((ny, nx), bool)
    vk[:-1, :-1] |= keep[:-1, :-1]
    vk[1:, :-1] |= keep[:-1, :-1]
    vk[:-1, 1:] |= keep[:-1, :-1]
    vk[1:, 1:] |= keep[:-1, :-1]
    ids = np.nonzero(vk.ravel())[0]
    idx.ravel()[ids] = np.arange(len(ids))
    verts = np.stack([X.ravel()[ids], Y.ravel()[ids], H.ravel()[ids]], 1)
    jj, ii = np.nonzero(keep[:-1, :-1])
    faces = np.stack([idx[jj, ii], idx[jj, ii + 1], idx[jj + 1, ii + 1], idx[jj + 1, ii]], 1)
    me = bpy.data.meshes.new(name)
    me.vertices.add(len(verts))
    me.vertices.foreach_set("co", verts.astype(np.float32).ravel())
    me.loops.add(len(faces) * 4)
    me.loops.foreach_set("vertex_index", faces.astype(np.int32).ravel())
    me.polygons.add(len(faces))
    me.polygons.foreach_set("loop_start", (np.arange(len(faces)) * 4).astype(np.int32))
    me.polygons.foreach_set("loop_total", np.full(len(faces), 4, np.int32))
    me.update(calc_edges=True)
    me.validate()
    zc = (H[jj, ii] + H[jj, ii + 1] + H[jj + 1, ii] + H[jj + 1, ii + 1]) / 4
    gx = (H[jj, ii + 1] + H[jj + 1, ii + 1] - H[jj, ii] - H[jj + 1, ii]) / (2 * MPP_G)
    gy = (H[jj + 1, ii] + H[jj + 1, ii + 1] - H[jj, ii] - H[jj, ii + 1]) / (2 * MPP_G)
    slope = np.hypot(gx, gy)
    mats, mi = mat_of(zc, slope, X[jj, ii], Y[jj, ii])
    for m in mats:
        me.materials.append(m)
    me.polygons.foreach_set("material_index", mi.astype(np.int32))
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    bpy.context.view_layer.objects.active = ob
    ob.select_set(True)
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(40))
    ob.select_set(False)
    C.attach(ob, b.root)
    return ob


def strata_mat(b):
    """sandstone in bands: the colour comes from the surface's height (wobbled by a soft noise), stepped through the
    strata colours (a heightmap wall is one tall face per cell, so bands must live in the material, not the faces)"""
    if "strata" in b.mats:
        return b.mats["strata"]
    m = C.mat("strata", STRATA[0])
    nt = m.node_tree
    emit = [n for n in nt.nodes if n.type == "EMISSION"][0]          # the first emission = the colour pass
    geo = [n for n in nt.nodes if n.type == "NEW_GEOMETRY"][0]
    sp = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(geo.outputs["Position"], sp.inputs[0])
    nz = nt.nodes.new("ShaderNodeTexNoise")
    nz.inputs["Scale"].default_value = 0.08
    nt.links.new(geo.outputs["Position"], nz.inputs["Vector"])
    wob = nt.nodes.new("ShaderNodeMath")
    wob.operation = "MULTIPLY_ADD"
    wob.inputs[1].default_value = 1.6
    nt.links.new(nz.outputs["Fac"], wob.inputs[0])
    nt.links.new(sp.outputs["Z"], wob.inputs[2])
    dv = nt.nodes.new("ShaderNodeMath")
    dv.operation = "DIVIDE"
    dv.inputs[1].default_value = 3.1
    nt.links.new(wob.outputs[0], dv.inputs[0])
    fr = nt.nodes.new("ShaderNodeMath")
    fr.operation = "FRACT"
    nt.links.new(dv.outputs[0], fr.inputs[0])
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.interpolation = "CONSTANT"
    els = ramp.color_ramp.elements
    stops = [0.0, 0.13, 0.34, 0.47, 0.71, 0.86]
    cols = [STRATA[0], STRATA[1], STRATA[2], STRATA[3], STRATA[4], STRATA[1]]
    while len(els) < len(stops):
        els.new(0.5)
    for e, st, c in zip(els, stops, cols):
        e.position = st
        e.color = list(C.srgb_to_lin(c)) + [1.0]
    nt.links.new(fr.outputs[0], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], emit.inputs["Color"])
    b.mats["strata"] = m
    return m


def _rock(b, x, y, z, s, col, seed, squash=0.7):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=s, location=(x, y, z + s * squash * 0.6))
    ob = bpy.context.object
    rng = random.Random(seed)
    for v in ob.data.vertices:
        v.co *= rng.uniform(0.82, 1.12)
    ob.scale = (1.0, rng.uniform(0.8, 1.2), squash)
    ob.data.materials.append(b.m("rock%s" % str(col), col))
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(35))
    C.attach(ob, b.root)
    return ob


# ------------------------------------------------------------------ outside: the butte
def k_cave(b):
    X, Y = grid()
    bd = _body_d(X, Y) + _noise(X, Y, 3, 0.35) * 0.7
    sd = np.minimum(_shape_d(SLOT, X, Y), _shape_d(FLARE, X, Y)) + _noise(X, Y, 4, 0.8) * 0.15
    # the cliff: from the talus at the foot to the top over ~2 m, a ledge 4.5 m up, a ragged top
    rise = np.clip(-bd / 2.2, 0, 1)
    H = TOP_H * (0.30 * np.clip(-bd / 0.9, 0, 1) + 0.70 * np.clip((-bd - 1.6) / 1.6, 0, 1))
    H += np.where(rise > 0.99, _noise(X, Y, 5, 0.18) * 1.1, 0)
    H = np.maximum(H, 0)
    # the slot canyon: open to the sky, walls straight down to the floor, a little rubble
    slot = np.clip(-sd / 0.5, 0, 1)
    H = H * (1 - slot) + 0.02 * slot
    keep = (bd < 0.6)
    keep[:-1, :-1] &= ~((H[:-1, :-1] < 0.05) & (H[1:, 1:] < 0.05) & (bd[:-1, :-1] > 0.3))

    def mats(zc, slope, xc, yc):
        ms = [strata_mat(b), b.m("buttetop", (0.70, 0.56, 0.40)), b.m("talus", (0.52, 0.42, 0.33))]
        mi = np.zeros(zc.shape, int)
        mi = np.where((slope < 0.5) & (zc > 3.0), 1, mi)
        mi = np.where((zc < 1.2) & (slope < 1.2), 2, mi)
        return ms, mi
    _mesh(b, X, Y, H, keep, mats, "butte")
    # the cave mouth: a dark arch at the slot's end, a lip of rock over it, rubble on the slot floor
    dark = b.m("mouthdark", (0.05, 0.05, 0.06))
    rz = -math.pi / 4
    mx, my = MOUTH[0] - _D[0] * 0.45, MOUTH[1] - _D[1] * 0.45
    b.box((mx, my, 1.2), (2.8, 0.9, 2.4), dark, rot=rz)
    ob = b.cyl((mx, my, 2.4), 1.4, 0.9, dark, segs=20, axis="Y")
    ob.rotation_euler = (math.pi / 2, 0, rz)
    b.tilt_box((MOUTH[0] - _D[0] * 1.0, MOUTH[1] - _D[1] * 1.0, 4.05), (3.8, 1.0, 0.6), strata_mat(b),
               rx=math.radians(-12), rz=rz)
    rng = random.Random(7)
    for k in range(9):
        t = rng.uniform(0.05, 0.85)
        q = rng.uniform(-1.0, 1.0)
        x = SLOT[1] + (MOUTH[0] - SLOT[1]) * t + q * _D[1]
        y = SLOT[2] + (MOUTH[1] - SLOT[2]) * t - q * _D[0]
        _rock(b, x, y, 0.0, rng.uniform(0.12, 0.35), (0.50, 0.40, 0.31), 100 + k)
    # talus blocks at the foot of the face, a few boulders out front
    for k in range(16):
        a = rng.uniform(0, 1)
        x = BODY[0] + 2 + a * (BODY[2] - BODY[0] - 4)
        if abs(x - SLOT[1]) < 4.5:
            continue
        _rock(b, x, BODY[1] - 0.6 + rng.uniform(-0.6, 0.4), 0.0, rng.uniform(0.3, 0.9), (0.56, 0.44, 0.33), 200 + k)
    for k in range(10):
        y = BODY[1] + 3 + rng.uniform(0, BODY[3] - BODY[1] - 6)
        _rock(b, BODY[0] - 0.4 + rng.uniform(-0.5, 0.3), y, 0.0, rng.uniform(0.3, 0.8), (0.56, 0.44, 0.33), 300 + k)
    # desert varnish streaks on the south face, a hardy shrub on the ledge
    return TOP_H + 1.0, 14.0


# ------------------------------------------------------------------ inside: the cutaway cave
def _nearest(walk, X, Y, steps=90):
    """for every cell: the nearest walkable cell's coordinates (grown outwards, 8 neighbours)"""
    nx_ = np.where(walk, X, np.nan)
    ny_ = np.where(walk, Y, np.nan)
    have = walk.copy()
    for _ in range(steps):
        best = np.full(X.shape, np.inf)
        bx = nx_.copy()
        by = ny_.copy()
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                if dx == 0 and dy == 0:
                    continue
                h = np.roll(np.roll(have, dy, 0), dx, 1)
                cx = np.roll(np.roll(nx_, dy, 0), dx, 1)
                cy = np.roll(np.roll(ny_, dy, 0), dx, 1)
                d = np.where(h, np.hypot(X - cx, Y - cy), np.inf)
                better = (~have) & (d < best)
                best = np.where(better, d, best)
                bx = np.where(better, cx, bx)
                by = np.where(better, cy, by)
        grow = (~have) & np.isfinite(best)
        if not grow.any():
            break
        nx_ = np.where(grow, bx, nx_)
        ny_ = np.where(grow, by, ny_)
        have |= grow
    return nx_, ny_, have


def _blur(a, r):
    """box blur (r cells, twice) with numpy only (the PC Blender has no scipy)"""
    for _ in range(2):
        for ax in (0, 1):
            p = np.pad(a, [(r, r) if i == ax else (0, 0) for i in range(2)], mode="edge")
            c = np.cumsum(p, axis=ax)
            c = np.concatenate([np.zeros_like(np.take(c, [0], axis=ax)), c], axis=ax)
            n = a.shape[ax]
            a = (np.take(c, range(2 * r + 1, 2 * r + 1 + n), axis=ax) - np.take(c, range(0, n), axis=ax)) / (2 * r + 1)
    return a


def in_cave(b, s):
    X, Y = grid()
    bd = _body_d(X, Y) + _noise(X, Y, 3, 0.35) * 0.7
    d = np.min([_shape_d(sh, X, Y) for sh in SHAPES + [SLOT, FLARE]], axis=0) + _noise(X, Y, 9, 0.9) * 0.12
    walk = d < 0
    nx_, ny_, have = _nearest(walk, X, Y)
    dist = np.where(have, np.hypot(X - nx_, Y - ny_), 9.0)
    # which side of its passage a rock cell is: north / east of it = back wall (kept to BACK), else camera side (STUB)
    # (a wall whose passage lies along the view, like the slot's sides, is cut low; a back wall ramps down to the cut
    # height 2-3 m out instead of stopping in a ragged step)
    back = ((X - nx_) + (Y - ny_)) > 0.5 * dist
    cap = np.where(back, STUB + (BACK - STUB) * np.clip((3.2 - dist) / 1.2, 0, 1), STUB)
    # walls stand on the floor beside them (raised chambers keep their walls): the raise is smoothed and only
    # lifts rock within ~3 m of a passage, so far rock stays at the cut height (no cliff lines where the nearest
    # passage switches from a raised chamber to a low one)
    fdy = floor_dy(X, Y)
    near_dy = np.where(have, floor_dy(np.nan_to_num(nx_), np.nan_to_num(ny_)), 0.0)
    lift = _blur(np.maximum(near_dy, 0.0), 6) * np.where(back, np.clip((3.4 - dist) / 0.9, 0, 1),
                                                        np.clip((1.6 - dist) / 1.0, 0, 1))   # camera side: slopes off
    cap = cap + lift
    # and no rock stands taller than what would hide floor behind it from the camera (looking north-east, 35 deg
    # down): a wall in front of another passage is cut down to where its top just clears that floor
    clear = np.full(X.shape, np.inf)
    fw = np.where(walk, fdy, 0.0)
    for k in range(1, 46):
        sh = np.zeros(X.shape, bool)
        sh[:-k, :-k] = walk[k:, k:]
        fb = np.zeros(X.shape)
        fb[:-k, :-k] = fw[k:, k:]
        clear = np.where(sh & ~walk, np.minimum(clear, k * MPP_G * 1.4142 * 0.70 + np.maximum(fb, 0.0)), clear)
    cap = np.minimum(cap, np.maximum(STUB + lift, clear))
    wall = np.minimum(cap, 0.25 + lift + dist * 7.0) + np.where(dist > 0.3, _noise(X, Y, 11, 1.4) * 0.06, 0)
    H = np.where(walk, 0.0, np.minimum(wall, cap))
    # the floor: broken and uneven (lumps, cracked slabs, a raised back chamber up a sloping passage, a wet hollow)
    rough = _noise(X, Y, 12, 0.7) * 0.07 + np.abs(_noise(X, Y, 13, 2.6)) * 0.05
    slabs = np.floor(_noise(X, Y, 14, 0.45) * 3.0) * 0.05                     # stepped slabs, a few cm each
    H = np.where(walk, 0.02 + fdy + rough + slabs, H)
    # the pit: a dark shaft in the back chamber
    pd = np.hypot(X - PIT[0], Y - PIT[1])
    H = np.where(pd < PIT[2], 1.2 - PIT[3] * np.clip((PIT[2] - pd) / 0.35, 0, 1), H)
    keep = bd < 0.6

    def mats(zc, slope, xc, yc):
        ms = [strata_mat(b), b.m("cap", CAP), b.m("cavefloor", FLOOR), b.m("pitdark", (0.04, 0.04, 0.05))]
        mi = np.zeros(zc.shape, int)
        dd = np.min([_shape_d(sh, xc, yc) for sh in SHAPES + [SLOT, FLARE]], axis=0) + _noise(xc, yc, 9, 0.9) * 0.12
        onfloor = dd < 0.05
        mi = np.where((slope < 0.6) & ~onfloor, 1, mi)                        # cut tops: dark section
        mi = np.where((slope < 0.8) & onfloor, 2, mi)                         # the floor
        mi = np.where(zc < floor_dy(xc, yc) - 0.4, 3, mi)                     # down the pit
        return ms, mi
    _mesh(b, X, Y, H, keep, mats, "cave")
    rng = random.Random(21)

    def fz(x, y):
        return float(floor_dy(np.array(x), np.array(y)))

    def on_floor(x, y, m=0.3):
        if min(float(_shape_d(sh2, np.array(x), np.array(y))) for sh2 in SHAPES) > -m:
            return False
        return all(math.hypot(x - bl[1], y - bl[2]) > bl[3] + 0.15 for bl in BLOCKS)

    # the still pool: dark water with a pale rim of flowstone
    b.cyl((4.2, 18.4, 0.015), 2.1, 0.03, b.m("poolrim", (0.62, 0.58, 0.52)), segs=36)
    b.cyl((4.2, 18.4, 0.025), 1.85, 0.03, b.m("pool", (0.06, 0.15, 0.19)), segs=36)
    b.cyl((4.0, 18.6, 0.04), 0.9, 0.005, b.m("poolshine", (0.16, 0.32, 0.36)), segs=24)
    # the wet hollow by the crawl: a skin of standing water
    b.cyl((6.4, 13.4, -0.27), 1.05, 0.02, b.m("puddle", (0.10, 0.14, 0.16)), segs=24)
    # the column, stalagmites in clusters (some broken off), fallen boulders, rubble along the walls
    stal = b.m("stal", (0.72, 0.62, 0.50))
    stal2 = b.m("stal2", (0.62, 0.53, 0.43))
    b.cyl((-2.2, 20.0, 1.75), 0.55, 3.5, stal, segs=14)
    b.cyl((-2.2, 20.0, 0.25), 0.75, 0.5, stal, segs=14)
    spikes = [(3.0, 11.6, 1.1), (3.5, 11.2, 0.6), (2.6, 11.9, 0.4), (-4.0, 13.2, 0.9), (-4.4, 13.6, 0.5),
              (6.6, 14.8, 0.7), (7.6, 17.6, 1.3), (7.9, 18.2, 0.6), (-8.6, 30.5, 0.8), (-12.6, 25.5, 0.6),
              (-9.4, 26.8, 0.45), (-15.2, 29.2, 1.2), (-14.8, 30.0, 0.5), (0.9, 21.4, 0.9), (1.4, 21.1, 0.4),
              (-5.6, 17.0, 0.55), (-3.6, 22.6, 1.0)]
    for i, (x, y, h) in enumerate(spikes):
        broken = i % 4 == 3
        bpy.ops.mesh.primitive_cone_add(vertices=10, radius1=0.28 * (0.6 + h * 0.4), radius2=0.12 if broken else 0.03,
                                        depth=h * (0.55 if broken else 1.0), location=(x, y, fz(x, y) + h * (0.55 if broken else 1.0) / 2))
        ob = bpy.context.object
        ob.data.materials.append(stal if i % 3 else stal2)
        C.attach(ob, b.root)
    for k, bl in enumerate(BLOCKS[5:]):
        x, y, r = bl[1], bl[2], bl[3]
        _rock(b, x, y, fz(x, y) - 0.1, r * 1.05, (0.54, 0.43, 0.33), 600 + k, squash=0.85)
        for j in range(4):                                     # chips round its foot
            a2 = rng.uniform(0, 6.28)
            xx, yy = x + math.cos(a2) * (r + 0.25), y + math.sin(a2) * (r + 0.25)
            _rock(b, xx, yy, fz(xx, yy), rng.uniform(0.07, 0.16), (0.50, 0.41, 0.33), 650 + k * 8 + j)
    n_rub = 0
    for k in range(260):
        if n_rub >= 70:
            break
        x = rng.uniform(BODY[0] + 1, BODY[2] - 1)
        y = rng.uniform(MOUTH_Y - 0.5, BODY[3] - 1)
        if not on_floor(x, y, 0.15):
            continue
        dwall = -min(float(_shape_d(sh2, np.array(x), np.array(y))) for sh2 in SHAPES)
        if dwall > 1.6 and rng.random() < 0.7:              # rubble gathers at the foot of the walls
            continue
        n_rub += 1
        _rock(b, x, y, fz(x, y), rng.uniform(0.06, 0.24), (0.50, 0.42, 0.34) if k % 2 else (0.44, 0.37, 0.31), 400 + k)
    # wet dark patches under drips
    wet = b.m("wetfloor", (0.24, 0.21, 0.20))
    for k in range(16):
        x = rng.uniform(-14, 8)
        y = rng.uniform(9, 33)
        if on_floor(x, y, 0.6):
            ob = b.cyl((x, y, fz(x, y) + 0.06), rng.uniform(0.25, 0.6), 0.01, wet, segs=14)
            ob.scale = (1.0, rng.uniform(0.5, 1.0), 1.0)
    # someone was here before: a rotted crate, a rusted lantern on its side, a faded red arrow painted on the rock
    # pointing up the side passage
    rust = b.m("rust", (0.42, 0.24, 0.14))
    wood = b.m("oldwood", (0.36, 0.28, 0.20))
    ob = b.box((-5.0, 15.6, fz(-5.0, 15.6) + 0.22), (0.8, 0.55, 0.44), wood, rot=0.4)
    ob.rotation_euler = (0.0, 0.12, 0.4)
    b.box((-4.7, 15.3, fz(-4.7, 15.3) + 0.47), (0.5, 0.36, 0.05), wood, rot=0.9)
    ob = b.cyl((-4.2, 16.2, fz(-4.2, 16.2) + 0.12), 0.11, 0.3, rust, segs=10, axis="X")
    ob.rotation_euler = (0.0, math.pi / 2, 0.7)
    paint = b.m("oldpaint", (0.58, 0.20, 0.12))
    for (dx, dz, w, h) in ((0.0, 0.0, 0.9, 0.12), (0.35, 0.18, 0.12, 0.45), (0.35, -0.18, 0.12, 0.45)):
        ob = b.box((-4.95 - dx * 0.65, 20.9 + dx * 0.76, fz(-4.95, 20.9) + 1.35 + dz), (w, 0.03, h), paint, rot=math.radians(-40))
        if dx != 0.0:
            ob.rotation_euler = (0.0, math.radians(45 if dz > 0 else -45), math.radians(-40))
    # the mystery: a ring of carved marks on the back chamber's far wall, glowing faintly violet, older than anyone
    gl = b.m("glyph", GLYPH)
    gx, gy = -11.0 + 4.55 * 0.70711, 29.0 + 4.55 * 0.70711
    gz = 1.2 + 1.55
    for k in range(14):
        a2 = k / 14.0 * 6.283
        r = 0.62 if k % 2 else 0.5
        px, pz = math.cos(a2) * r, math.sin(a2) * r
        ob = b.box((gx + px * 0.70711, gy - px * 0.70711, gz + pz), (0.07, 0.04, 0.22 if k % 3 else 0.12), gl, glow=True,
                   rot=math.radians(-45))
        ob.rotation_euler = (0.0, -a2 + math.pi / 2, math.radians(-45))
    b.box((gx, gy, gz), (0.1, 0.04, 0.1), gl, glow=True, rot=math.radians(-45))
    b.lamps.append([round(gx - 0.8, 2), round(gy - 0.8, 2), round(gz, 2), 0.55, GLYPH[0], GLYPH[1], GLYPH[2]])
    # glowing fungus along the main chamber's back walls (light the room cyan), blue crystals in the back chamber
    fun = b.m("fungus", FUNGUS)
    for (cx, cy, n) in ((5.2, 21.0, 7), (-3.6, 21.2, 6), (7.4, 14.2, 5), (0.6, 21.6, 5)):
        z0 = fz(cx, cy - 0.8)
        for k in range(n):
            x = cx + rng.uniform(-0.6, 0.6)
            y = cy + rng.uniform(-0.3, 0.3)
            z = z0 + rng.uniform(0.2, 1.6)
            b.cyl((x, y, z), rng.uniform(0.07, 0.14), 0.03, fun, segs=10, glow=True)
        b.lamps.append([round(cx, 2), round(cy - 0.8, 2), round(z0 + 1.0, 2), 0.8, FUNGUS[0], FUNGUS[1], FUNGUS[2]])
    cry = b.m("crystal", CRYSTAL)
    for (cx, cy) in ((-14.6, 27.6), (-8.2, 31.8), (-12.0, 32.8), (-14.8, 30.4)):
        z0 = 1.2
        for k in range(5):
            h = rng.uniform(0.4, 1.1)
            ob = b.box((cx + rng.uniform(-0.35, 0.35), cy + rng.uniform(-0.3, 0.3), z0 + h / 2), (0.14, 0.14, h), cry, glow=True)
            ob.rotation_euler = (rng.uniform(-0.4, 0.4), rng.uniform(-0.4, 0.4), rng.uniform(0, 3))
        b.lamps.append([round(cx + 0.6, 2), round(cy - 0.6, 2), round(z0 + 0.8, 2), 0.9, CRYSTAL[0], CRYSTAL[1], CRYSTAL[2]])
    s["spots"] = []
    return s


# the walk-in plan: bounding box (for the dither swap), the shapes the game walks on, the mouth as the door
T.INSIDE["town_cave"] = {"inner": [BODY[0], BODY[1], BODY[2], BODY[3]], "walls": [BODY[0], BODY[1], BODY[2], BODY[3]],
                         "floor": 0.0, "back": BACK, "doors": [[0.0, 2.9]], "replace": True, "top": True, "cave": True,
                         "shapes": SHAPES, "slot": SLOT, "flare": FLARE, "mouth_y": MOUTH_Y, "blocks_c": BLOCKS, "pit": PIT, "levels": LEVELS,
                         "body": BODY, "body_r": BODY_R, "fn": in_cave}
T.KINDS["town_cave"] = (k_cave, ["landmark", "cave", "enter", "climb"], BODY[2] - BODY[0], BODY[3] - BODY[1])
# the piece is placed at its footprint centre: the layout's origin (the slot mouth) sits at -centre
CENTRE = [(BODY[0] + BODY[2]) / 2, (BODY[1] + BODY[3]) / 2]
T.INSIDE["town_cave"]["centre"] = CENTRE


if __name__ == "__main__":
    T.main()
