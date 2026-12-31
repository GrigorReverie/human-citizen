"""V3 phase 2 round 7: the walk-in cave, as a building of rock (same passes and atlas as the town kit, town.py).

Outside (town_cave): a low ledge of tilted sandstone on the open north valley floor east of Halden, and a cut in the
ground that runs down under it to a dark mouth (12-30; it was a butte the size of the whole cave). The cut runs along
the camera's view, so its floor and the mouth are seen (fixed-camera rule: design for 45 degrees).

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
BODY = [-20.0, -0.5, 27.0, 48.5]      # the butte's footprint (rounded rect); round 8 grew it north + east for the deep cave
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
# 12-30 (Grigor: "I don't want to see basically a building of the size of the cave"): the cave lies under open desert.
# All that shows is a low tilted ledge, with a cut in the ground running down under it: the cut's floor sinks SINK metres
# from its outer end to the mouth, and the whole cave lies that much below the land
SINK = 2.4


def sunk(X, Y):
    """how far below the land the cut's floor lies here (same rule as valley_scatter.cave_sunk)"""
    t = (X - SLOT[1]) * _D[0] + (Y - SLOT[2]) * _D[1]
    return SINK * np.clip((t + 2.0) / 10.5, 0, 1)


SHAPES = [
    ["s", 1.0, 5.4, 0.0, 10.5, 1.5],              # entrance tunnel
    ["e", 1.0, 16.0, 7.0, 6.0],                   # main chamber
    ["s", -4.5, 18.5, -10.0, 25.0, 1.25],         # side passage (up to the back chamber)
    ["c", -11.0, 29.0, 4.6],                      # back chamber
    ["s", 5.5, 13.0, 9.5, 9.0, 1.0],              # a short dead-end crawl east of the main chamber
    # round 8 (Grigor 12-20 "caves should be a lot more challenging and more mysterious"): a loop with two junctions
    # that look alike, a scree climb to a ledge with a rope drop into a sunken hall, a flooded sump back, a squeeze
    # to a hidden chamber, the 2209 survey party's last camp
    ["c", -7.3, 21.8, 2.0],                       # junction A (on the side passage)
    ["s", -8.8, 21.2, -15.0, 19.2, 1.0],          # A's blind west passage (ends in an alcove)
    ["c", -15.6, 19.0, 1.4],
    ["s", 6.4, 19.8, 13.6, 25.6, 1.2],            # the loop: main chamber north-east to junction B
    ["c", 14.5, 26.5, 2.0],                       # junction B (looks like A)
    ["s", 15.6, 25.0, 19.0, 19.6, 0.9],           # B's blind south crawl
    ["c", 19.4, 19.0, 1.2],
    ["s", 13.4, 28.0, 7.6, 33.4, 1.1],            # B north-west to the gallery
    ["e", 4.5, 34.5, 4.2, 3.0],                   # the gallery
    ["s", 0.6, 34.0, -6.6, 31.2, 1.0],            # gallery west up to the back chamber (closes the loop)
    ["s", 16.0, 26.8, 19.6, 27.6, 1.1],           # B east to the scree
    ["s", 19.6, 27.6, 21.4, 32.4, 1.3],           # the scree slope
    ["c", 21.5, 34.0, 2.0],                       # the ledge on top
    ["s", 21.2, 35.4, 20.6, 37.8, 1.0],           # the drop (rope) down into the hall
    ["e", 17.5, 41.6, 5.6, 3.8],                  # the sunken hall
    ["s", 13.2, 40.6, 8.2, 36.6, 1.1],            # the flooded sump between hall and gallery
    ["s", 1.4, 37.2, -5.4, 42.0, 0.5],            # the squeeze (crawl only)
    ["c", -8.5, 43.6, 3.2],                       # the hidden chamber
]
BLOCKS = [
    ["c", 4.2, 18.4, 2.1],                        # the still pool
    ["c", -2.2, 20.0, 0.7],                       # the column
    ["c", 3.0, 11.6, 0.45],                       # stalagmites
    ["c", -4.0, 13.2, 0.4],
    # fallen boulders to pick a way round (round 7b), more in the round 8 passages
    ["c", 1.35, 8.1, 0.45],
    ["c", -1.6, 12.7, 0.75],
    ["c", 5.4, 21.4, 0.6],
    ["c", -6.79, 22.14, 0.5],
    ["c", -14.4, 27.0, 0.8],
    ["c", 10.0, 22.6, 0.55],
    ["c", 5.9, 35.6, 0.7],
    ["c", 15.6, 43.6, 0.6],
    # the hidden chamber's ring of standing stones
] + [["c", round(-8.5 + 1.9 * math.cos(k * 0.7854 + 0.3), 2), round(43.6 + 1.9 * math.sin(k * 0.7854 + 0.3), 2), 0.22]
     for k in range(8)] + [
    # the survey camp: the collapsed tent, the crates
    ["c", 21.0, 42.2, 0.9],
    ["c", 19.0, 43.9, 0.45],
]
# the pit is a drop now (gameplay: he can fall in), not a block
# floor levels (metres above the cave's base floor). "c" x, y, r, dy / "r" x0, y0, x1, y1, r, dy0, dy1 (a ramp) /
# "e" x, y, rx, ry, dy. Soft 0.5 m edges; raised ones take the max, sunken ones the min, then they add.
LEVELS = [
    ["c", -11.0, 29.0, 4.9, 1.2],
    ["r", -4.5, 18.5, -10.0, 25.0, 1.7, 0.0, 1.2],
    ["c", -4.4, 21.6, 1.9, 0.6],
    ["c", 6.4, 13.4, 1.5, -0.3],
    ["c", -7.3, 21.8, 2.3, 0.62],                  # junction A sits half way up the side passage
    ["r", -8.8, 21.2, -15.6, 19.0, 1.6, 0.62, 0.35],
    ["r", 0.6, 34.0, -6.6, 31.2, 1.5, 0.0, 1.2],   # gallery up to the back chamber
    ["r", 19.6, 27.6, 21.4, 32.4, 1.8, 0.0, 3.0],  # the scree slope
    ["c", 21.5, 34.0, 2.5, 3.0],                   # the ledge
    ["e", 17.5, 41.6, 5.9, 4.1, -1.0],             # the sunken hall
    ["r", 21.2, 36.6, 20.6, 38.4, 1.2, -1.0, -1.0],  # foot of the drop
    ["r", 8.0, 36.4, 13.0, 40.4, 1.4, -0.2, -1.0], # the sump floor
    ["c", 10.6, 38.6, 1.5, -1.9],                  # its deep middle (swim)
    ["c", -8.5, 43.6, 3.5, -0.4],                  # the hidden chamber
]
DROPS = [[19.8, 36.6, 21.9, 36.2, 4.0]]           # ax, ay, bx, by, h: an edge where the floor falls h metres (rope)
WATER = [["s", 13.4, 40.8, 8.6, 36.8, 1.3, -0.4], ["c", 13.9, 41.2, 2.4, -0.4]]   # shapes + surface height
SCREE = [["s", 19.6, 27.6, 21.4, 32.4, 1.3]]
SQUEEZE = [["s", 1.4, 37.2, -5.4, 42.0, 0.5]]
DEEP = [["c", -8.5, 43.6, 3.6], ["e", 17.5, 41.6, 6.0, 4.2], ["s", 13.2, 40.6, 8.2, 36.6, 1.3]]
CAMP = [20.0, 42.4]
POOLS = [(4.2, 18.4, 2.0), (6.4, 13.4, 1.0)]          # the still pool, the wet hollow by the crawl


def floor_dy(X, Y):
    """the floor's height above the base floor at X, Y (same rule as valley_scatter.cave_floor_dy)"""
    up = np.zeros(np.shape(X))
    down = np.zeros(np.shape(X))
    for lv in LEVELS:
        if lv[0] == "c":
            d = np.hypot(X - lv[1], Y - lv[2])
            v = lv[4] * np.clip((lv[3] - d) / 0.5, 0, 1)
        elif lv[0] == "e":
            d = (np.hypot((X - lv[1]) / lv[3], (Y - lv[2]) / lv[4]) - 1.0) * min(lv[3], lv[4])
            v = lv[5] * np.clip(-d / 0.5, 0, 1)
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
# the rock itself: bands, streaks and blots down its face, and its loose stones, floor, drips (cave_gen.py lays other lands' rock in)
ROCK = {"band": [(0.0, (0.50, 0.38, 0.28)), (0.10, (0.58, 0.44, 0.32)), (0.38, (0.47, 0.36, 0.27)),
                 (0.45, (0.55, 0.42, 0.30)), (0.74, (0.62, 0.48, 0.35)), (0.80, (0.51, 0.38, 0.27))],
        "streak": [(0.0, (0.50, 0.46, 0.46)), (0.40, (0.78, 0.72, 0.68)), (0.50, (1, 1, 1)), (0.64, (1.0, 0.84, 0.70))],
        "trodden": (0.45, 0.39, 0.33), "grit": (0.27, 0.24, 0.225), "scree": (0.50, 0.42, 0.34), "tilt": 0.10,
        "bedtop": (0.74, 0.55, 0.38), "bedtop2": (0.80, 0.61, 0.42), "cutfloor": (0.66, 0.49, 0.34), "cutgrit": (0.52, 0.40, 0.30),
        "cutsand": (0.80, 0.59, 0.39), "block": (0.66, 0.50, 0.35), "block2": (0.60, 0.44, 0.31), "loose": (0.70, 0.53, 0.37),
        "chip": (0.62, 0.47, 0.34), "water": ((0.10, 0.20, 0.22), (0.04, 0.09, 0.12))}
WHOLE = [(-5.2, 21.2, 1.1), (-6.2, 23.7, 1.1), (15.8, 28.3, 1.1), (-7.78, 32.22, 1.0), (-6.27, 45.83, 1.4)]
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


def _boulder(b, x, y, z, s, col, seed, tall=0.85):
    """a fallen block of the cave's own rock: flat broken faces, worn edges (the round 7 ones read as low-poly balls)"""
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=4, radius=s, location=(x, y, z + s * (tall - 0.35)))
    ob = bpy.context.object
    rng = np.random.RandomState(seed)
    n = rng.normal(size=(13, 3))
    n /= np.linalg.norm(n, axis=1, keepdims=True)
    cut = rng.uniform(0.62, 0.95, 13)
    for v in ob.data.vertices:
        d = np.array(v.co) / s
        k = min(1.0, float(np.min(np.where(n @ d > 0.05, cut / np.maximum(n @ d, 0.05), 9.0))))
        g = 0.03 * math.sin(d[0] * 9 + seed) * math.sin(d[1] * 11) + 0.02 * math.sin(d[2] * 17 + d[0] * 13)
        v.co = Vector(d * s * (k * 1.08 + g))
    ob.scale = (1.0, rng.uniform(0.85, 1.15), tall)
    ob.data.materials.append(b.m("rock%s" % str(col), col))
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(28))
    C.attach(ob, b.root)
    return ob


def _kind(b, ob, k):
    if not hasattr(b, "kinds"):
        b.kinds = []
    b.kinds.append((ob, k))


def _fungus(b, cx, cy, z0, n, rng):
    """12-30 (Grigor: the glow "just sits like glowing lights"): shelf fungus growing out of the rock face itself, in
    tiers round a few old clumps, big ones over small, and a few buttons in the grit at the wall's foot"""
    dg = bpy.context.evaluated_depsgraph_get()
    look = Vector((0.7071, 0.7071, 0.0))
    cap = b.m("fungcap", (0.24, 0.40, 0.36))
    pale = b.m("fungpale", (0.46, 0.60, 0.52))
    got = 0
    for c in range(max(2, n // 2)):
        u, w = rng.uniform(-1.1, 1.1), rng.uniform(0.35, 1.7)
        for k in range(rng.randint(5, 9)):
            r = rng.uniform(0.07, 0.24) * (1.0 - 0.05 * k)
            at = Vector((cx + (u + rng.gauss(0, 0.32)) * 0.7071, cy - (u + rng.gauss(0, 0.32)) * 0.7071, z0 + max(0.12, w + rng.gauss(0, 0.26))))
            hit, loc, nor, _i, _o, _m = bpy.context.scene.ray_cast(dg, at - look * 2.2, look, distance=5.0)
            if not hit or loc.z < z0 + 0.05 or _o.name.startswith(("Ico", "Sph")):      # (on the rock face, not on a boulder)
                continue
            bpy.ops.mesh.primitive_uv_sphere_add(segments=14, ring_count=8, radius=r, location=tuple(loc - look * r * 0.25))
            ob = bpy.context.object
            sd = rng.uniform(0, 6)
            for v in ob.data.vertices:
                a2 = math.atan2(v.co.y, v.co.x)
                v.co.xy *= 1.0 + 0.10 * math.sin(a2 * 5 + sd) + 0.05 * math.sin(a2 * 9 + sd * 2)
                v.co.z *= 0.42 if v.co.z > 0 else 0.16
            ob.rotation_euler = (rng.uniform(-0.15, 0.15), rng.uniform(-0.15, 0.15), 0.0)
            ob.data.materials.append(cap if rng.random() < 0.7 else pale)
            bpy.ops.object.shade_smooth()
            C.attach(ob, b.root)
            _kind(b, ob, "g")
            got += 1
    print("fungus", cx, cy, got)


def _crystals(b, cx, cy, z0, seed):
    """12-30: a vein of crystal broken open: six-sided points of every size leaning out from one split in the rock,
    small ones crowding the big ones' feet, in a collar of the dark stone they grew in (they were five white sticks)"""
    rng = random.Random(seed)
    body = [b.m("cry%d" % i, c) for i, c in enumerate(((0.20, 0.28, 0.42), (0.30, 0.40, 0.56), (0.42, 0.53, 0.68)))]
    for k in range(9):
        a2 = rng.uniform(0, 6.283)
        d = rng.uniform(0.18, 0.62)
        _rock(b, cx + math.cos(a2) * d, cy + math.sin(a2) * d, z0 - 0.06, rng.uniform(0.09, 0.22), (0.24, 0.21, 0.21), seed * 50 + k)
    axis = rng.uniform(0, 3.14)
    for k in range(17):
        big = k < 4
        ln = rng.uniform(0.75, 1.35) if big else rng.uniform(0.16, 0.6)
        r = ln * rng.uniform(0.10, 0.15) if big else ln * rng.uniform(0.13, 0.22)
        t = rng.uniform(-0.25, 0.25) if big else rng.uniform(-0.6, 0.6)
        x, y = cx + math.cos(axis) * t + rng.uniform(-0.1, 0.1), cy + math.sin(axis) * t + rng.uniform(-0.1, 0.1)
        lean = Vector((math.cos(axis) * t * 1.3 + rng.uniform(-0.35, 0.35), math.sin(axis) * t * 1.3 + rng.uniform(-0.35, 0.35), 1.0)).normalized()
        vs, tip = [], ln * rng.uniform(0.68, 0.80)
        sx = rng.uniform(0.75, 1.0)
        for zz, rr in ((-0.12, r * 0.92), (tip, r)):
            vs += [(math.cos(j * 1.0472) * rr, math.sin(j * 1.0472) * rr * sx, zz + (0.10 * r * math.sin(j * 2.1 + k) if zz > 0 else 0)) for j in range(6)]
        vs.append((r * rng.uniform(-0.25, 0.25), 0.0, ln))
        fs = [(j, (j + 1) % 6, 6 + (j + 1) % 6, 6 + j) for j in range(6)] + [(6 + j, 6 + (j + 1) % 6, 12) for j in range(6)]
        me = bpy.data.meshes.new("cry")
        me.from_pydata(vs, [], fs)
        ob = bpy.data.objects.new("cry", me)
        bpy.context.collection.objects.link(ob)
        ob.location = (x, y, z0)
        ob.rotation_mode = "QUATERNION"
        ob.rotation_quaternion = lean.to_track_quat("Z", "Y")
        me.materials.append(body[rng.randrange(3)])
        C.attach(ob, b.root)
        _kind(b, ob, "b")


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


def _flow(b, x, y, z, r0, r1, h, mat, seed):
    """dripstone: a stack of rings that bulge and lean, ribbed down its sides (stalagmites, the column)"""
    rng = random.Random(seed)
    segs, rows = 12, max(4, int(h / 0.16))
    ph = rng.uniform(0, 6.28)
    lx, ly = rng.uniform(-0.06, 0.06) * h, rng.uniform(-0.06, 0.06) * h
    vs, fs = [], []
    for j in range(rows + 1):
        t = j / rows
        r = r0 + (r1 - r0) * t ** 0.72
        r *= rng.uniform(0.86, 1.14) if 0 < j < rows else 1.0
        for i in range(segs):
            a = i / segs * 6.283
            rr = r * (1.0 + 0.13 * math.sin(a * 4 + ph) + 0.07 * math.sin(a * 7 + ph * 2))
            vs.append((x + lx * t + math.cos(a) * rr, y + ly * t + math.sin(a) * rr, z + h * t))
    for j in range(rows):
        for i in range(segs):
            k = (i + 1) % segs
            fs.append((j * segs + i, j * segs + k, (j + 1) * segs + k, (j + 1) * segs + i))
    fs.append(tuple(rows * segs + i for i in range(segs)))
    me = bpy.data.meshes.new("flow")
    me.from_pydata(vs, [], fs)
    me.materials.append(mat)
    me.update()
    ob = bpy.data.objects.new("flow", me)
    bpy.context.collection.objects.link(ob)
    bpy.context.view_layer.objects.active = ob
    ob.select_set(True)
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(50))
    ob.select_set(False)
    C.attach(ob, b.root)
    return ob


# ------------------------------------------------------------------ outside: the ledge over the cut
OUT = [-12.0, -8.0, 13.0, 17.0]        # the drawn patch of land round the mouth
OUT_LIFT = SINK + 0.3                 # its picture stands this much higher (heights below 0 are lost), the game sets it lower


def ledge(X, Y):
    """the outcrop's height: a bed of sandstone tilted up out of the sand, its broken face over the mouth, its back
    running down into the ground behind; low broken blocks along both sides of the cut"""
    a = (X - MOUTH[0]) * _D[0] + (Y - MOUTH[1]) * _D[1]             # behind the mouth
    q = (X - MOUTH[0]) * _D[1] - (Y - MOUTH[1]) * _D[0]             # to its right
    n1, n2 = _noise(X, Y, 3, 0.45), _noise(X, Y, 5, 1.1)
    bv, be = _cells(X, Y, 1.9, 61)
    sv, se = _cells(X, Y, 0.75, 63)
    # it stands highest on the right of the mouth and dips to the left until the sand has it: no two sides alike
    tilt = np.interp(q, [-9.0, -5.0, -1.5, 1.5, 3.2, 5.6], [0.0, 0.34, 0.74, 1.0, 1.06, 0.45])
    side = np.clip((q + 8.2 + 1.2 * n1 - 1.3 * bv) / 1.2, 0, 1) * np.clip((4.9 + 0.7 * n1 - 1.5 * bv - q - 0.18 * np.clip(a, 0, 9)) / 0.7, 0, 1)
    # the face steps back in big broken corners away from the mouth
    back = np.where(q < 0, 0.30, 0.42) * np.clip(np.abs(q) - 1.2, 0, 9) + 1.5 * (bv - 0.5) * np.clip(np.abs(q) - 1.4, 0, 1)
    face = np.clip((a + 1.0 - back + 0.25 * (sv - 0.5)) / 0.30, 0, 1)
    top = 2.7 * tilt * np.clip(1.0 - (a + 0.6) / (6.6 + 1.2 * n1), 0, 1) ** 0.8
    step = np.floor(top / 0.55 + 0.9 * bv - 0.10 * q) * 0.55              # it breaks along its beds
    H = side * face * (0.35 * top + 0.65 * step) * (0.80 + 0.30 * sv)
    H = H - np.where(H > 0.35, 0.34 * np.clip(1.0 - be / 0.09, 0, 1) + 0.12 * np.clip(1.0 - se / 0.06, 0, 1), 0)
    # the cut's shoulders
    lane = np.abs(q) - 1.75 - 0.25 * n2 - np.clip(-a - 5.0, 0, 3) * 0.55
    arm = np.clip(lane / 0.25, 0, 1) * np.clip((1.9 - lane - 0.8 * bv) / 0.4, 0, 1) * np.clip((a + 7.4 + n1) / 5.0, 0, 1) * np.clip((0.6 - a) / 0.4, 0, 1)
    H = np.maximum(H, arm * (0.35 + 1.05 * bv) * np.where(bv > 0.52, 1.0, 0.12))
    return np.maximum(H, 0.0)


def _slot_d(X, Y):
    return np.minimum(_shape_d(SLOT, X, Y), _shape_d(FLARE, X, Y))


def out_solids():
    """the ledge as circles the game's bodies walk round"""
    xs, ys = np.meshgrid(np.arange(OUT[0], OUT[2], 0.9), np.arange(OUT[1], OUT[3], 0.9))
    h = _blur(ledge(*np.meshgrid(np.arange(OUT[0], OUT[2], 0.1), np.arange(OUT[1], OUT[3], 0.1))), 2)
    out = []
    for x, y in zip(xs.ravel(), ys.ravel()):
        j, i = int((y - OUT[1]) / 0.1), int((x - OUT[0]) / 0.1)
        if h[min(j, h.shape[0] - 1), min(i, h.shape[1] - 1)] > 0.45 and float(_slot_d(np.array(x), np.array(y))) > 0.45:
            out.append([round(float(x), 2), round(float(y), 2), 0.62])
    return out


def k_cave(b):
    xs = np.arange(OUT[0], OUT[2] + 1e-6, 0.07)
    ys = np.arange(OUT[1], OUT[3] + 1e-6, 0.07)
    X, Y = np.meshgrid(xs, ys)
    sd = _slot_d(X, Y) + _noise(X, Y, 4, 0.8) * 0.13
    a = (X - MOUTH[0]) * _D[0] + (Y - MOUTH[1]) * _D[1]
    L = ledge(X, Y)
    L = np.maximum(L, _blur(L, 6) * (0.45 + 0.25 * _noise(X, Y, 72, 1.6).clip(-1, 1)))      # its foot stands in its own rubble
    bv, be = _cells(X, Y, 0.55, 67)
    dn = sunk(X, Y)
    # the cut: broken walls that step in and out, a floor of trodden sand and rubble going down
    # (beds of rock cross it as low worn steps, the sand has drifted over the rest)
    tt = dn / SINK * 6.0 + 0.35 * _noise(X, Y, 70, 0.6)
    ledge_k = np.clip((np.abs(tt - np.round(tt)) - 0.30) / 0.10, 0, 1)
    floor = -dn + 0.10 * ledge_k * np.clip(dn, 0, 1) + 0.03 + np.abs(_noise(X, Y, 13, 2.2)) * 0.05 + 0.22 * np.clip(1.0 + sd / 0.5, 0, 1) * bv
    lip = np.clip(0.06 + 0.22 * bv - 0.30 * np.clip((sd - 0.15) / 0.9, 0, 2) + 0.04 * _noise(X, Y, 68, 2.0), 0.0, 0.4)
    rim = np.clip(dn / 0.8, 0, 1)
    H = np.maximum(L, lip * rim)
    wall = np.clip((sd + 0.22 * bv * rim) / 0.16, 0, 1)
    H = floor * (1 - wall) + H * wall
    under = (a > -1.05) & (sd < 0.6)                                   # over the mouth the bed closes again
    H = np.where(under, np.maximum(L, 0.7), H)
    keep = (H > 0.05) | (sd < 0.25 + 0.35 * bv * rim)
    keep &= ~((sd < 0.75) & (dn < 0.26 + 0.55 * (_cells(X, Y, 1.3, 73)[0] - 0.4) + 0.26 * _noise(X, Y, 71, 0.8) + 0.16 * bv))                   # the cut's outer end runs out into the sand

    def at_(A, x, y):
        return A[np.clip(np.rint((y - ys[0]) / 0.07).astype(int), 0, A.shape[0] - 1), np.clip(np.rint((x - xs[0]) / 0.07).astype(int), 0, A.shape[1] - 1)]

    def mats(zc, slope, xc, yc):
        ms = [strata_mat(b), b.m("bedtop", ROCK["bedtop"]), b.m("cutfloor", ROCK["cutfloor"]), b.m("cutgrit", ROCK["cutgrit"]),
              b.m("bedtop2", ROCK["bedtop2"])]
        s_ = at_(sd, xc, yc)
        v = at_(bv, xc, yc)
        mi = np.zeros(zc.shape, int)
        mi = np.where(slope < 0.9, np.where(_noise(xc, yc, 69, 1.4) > 0.2, 4, 1), mi)
        inside = (s_ < -0.02) & (zc < -at_(dn, xc, yc) + 0.35)
        mi = np.where(inside & (slope < 1.6), np.where((v > 0.86) | (s_ > -0.28), 3, np.where(at_(ledge_k, xc, yc) > 0.6, 1, 2)), mi)
        mi = np.where(inside & (slope < 1.6) & (at_(dn, xc, yc) < 0.55 + 0.5 * v), 5, mi)
        return ms + [b.m("cutsand", ROCK["cutsand"])], mi
    _mesh(b, X, Y, H, keep, mats, "ledge")
    # the mouth: black under the bed, a sagging slab for its lintel, blocks fallen from it
    dark = b.m("mouthdark", (0.03, 0.03, 0.035))
    rz = -math.pi / 4
    mx, my = MOUTH[0] - _D[0] * 0.95, MOUTH[1] - _D[1] * 0.95
    b.box((mx, my, -SINK + 0.85), (2.7, 0.35, 1.7), dark, rot=rz)
    ob = b.cyl((mx, my, -SINK + 1.55), 1.32, 0.35, dark, segs=24, axis="Y")
    ob.rotation_euler = (math.pi / 2, 0, rz)
    ob.scale = (1.0, 0.62, 1.0)
    # what came down when it broke: blocks leaning in the corners of the mouth, so it is a gap between rocks, not a door
    for (q, t, z, r, k) in ((-1.45, 7.9, 0.1, 0.85, 1), (1.55, 8.2, 0.2, 0.55, 2), (-1.5, 8.3, 1.6, 0.62, 3), (-0.55, 8.35, 2.35, 0.72, 5), (0.55, 8.35, 2.45, 0.70, 8), (1.45, 8.3, 1.95, 0.66, 4),
                            (1.45, 6.7, 0.1, 0.45, 6), (-1.55, 6.0, 0.0, 0.5, 7)):
        x, y = SLOT[1] + _D[0] * t + q * _D[1], SLOT[2] + _D[1] * t - q * _D[0]
        _boulder(b, x, y, -float(sunk(x, y)) + z, r, ROCK["block"] if k % 2 else ROCK["block2"], 160 + k, 0.8)
    rng = random.Random(7)
    for k in range(16):
        t, q = rng.uniform(1.5, 9.0), rng.choice((-1, 1)) * rng.uniform(0.75, 1.35)
        x, y = SLOT[1] + _D[0] * t + q * _D[1], SLOT[2] + _D[1] * t - q * _D[0]
        _rock(b, x, y, -float(sunk(x, y)), rng.uniform(0.10, 0.30), ROCK["chip"], 100 + k)
    for (x, y, r, k) in ((-7.6, 1.6, 0.55, 1), (-3.2, -4.0, 0.42, 2), (7.6, 4.4, 0.5, 3), (9.4, 9.6, 0.7, 4), (-3.4, 11.2, 0.6, 5), (3.2, 15.2, 0.45, 6)):
        _boulder(b, x, y, 0.0, r, ROCK["loose"], 200 + k, 0.7)
        for j in range(4):
            c = rng.uniform(0, 6.28)
            _rock(b, x + math.cos(c) * (r + 0.3), y + math.sin(c) * (r + 0.3), 0.0, rng.uniform(0.07, 0.18), ROCK["block"], 230 + k * 8 + j)
    return 7.0, 5.0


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


DRESS = None        # what stands in it: None = Lowhollow's own things, below; cave_gen.py gives a generated cave its own
LIFT = 2.0          # the whole cutaway stands this much higher in its picture (and the game sets it as much lower), so
                    # the sunken hall and the pit have heights above 0: below 0 the height picture clipped and cut
                    # the captain off at the knees there


def _cells(X, Y, size, seed):
    """broken rock: a jittered cell pattern. Returns a random 0..1 per cell and the distance to the cell's edge (m)"""
    rng = np.random.RandomState(seed)
    gx, gy = np.floor(X / size).astype(int), np.floor(Y / size).astype(int)
    ox, oy = gx.min() - 1, gy.min() - 1
    sh = (gy.max() - oy + 3, gx.max() - ox + 3)
    jx, jy, val = rng.uniform(0.1, 0.9, sh), rng.uniform(0.1, 0.9, sh), rng.uniform(0, 1, sh)
    d1 = np.full(X.shape, 1e9)
    d2 = np.full(X.shape, 1e9)
    v = np.zeros(X.shape)
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            iy, ix = gy + dy - oy, gx + dx - ox
            d = np.hypot(X - (gx + dx + jx[iy, ix]) * size, Y - (gy + dy + jy[iy, ix]) * size)
            near = d < d1
            d2 = np.where(near, d1, np.minimum(d2, d))
            v = np.where(near, val[iy, ix], v)
            d1 = np.where(near, d, d1)
    return v, (d2 - d1) * 0.5


def _plan_d(X, Y):
    """the drawn floor: the walked shapes with nooks bitten out of the rock (never narrower than what he walks on)"""
    d = np.min([_shape_d(sh, X, Y) for sh in SHAPES + [SLOT, FLARE]], axis=0)
    v, _e = _cells(X, Y, 1.15, 31)
    return d + _noise(X, Y, 9, 0.9) * 0.12 - 0.42 * np.clip(v - 0.35, 0, 1) * (1.0 - _smooth_wall(X, Y))


def _smooth_wall(X, Y):
    """1 where something is painted or cut on the wall (the red arrows, the glyph rings): the rock stays whole there"""
    k = np.zeros(X.shape)
    for (x, y, r) in WHOLE:
        k = np.maximum(k, np.clip((r + 0.5 - np.hypot(X - x, Y - y)) / 0.5, 0, 1))
    return k


def rock_mat(b):
    """round 9: the cave's own rock. The butte's bands run through it, but tilted, uneven and stained: damp, dark at the
    foot, rust and black streaks down the face (the clean even stripes read as painted card)"""
    if "caverock" in b.mats:
        return b.mats["caverock"]
    m = C.mat("caverock", STRATA[0])
    nt = m.node_tree
    N, L = nt.nodes, nt.links
    emit = [n for n in N if n.type == "EMISSION"][0]
    geo = [n for n in N if n.type == "NEW_GEOMETRY"][0]

    def noise(scale, stretch, detail=3.0):
        mp = N.new("ShaderNodeVectorMath")
        mp.operation = "MULTIPLY"
        mp.inputs[1].default_value = stretch
        L.new(geo.outputs["Position"], mp.inputs[0])
        n = N.new("ShaderNodeTexNoise")
        n.inputs["Scale"].default_value = scale
        n.inputs["Detail"].default_value = detail
        L.new(mp.outputs[0], n.inputs["Vector"])
        return n.outputs["Fac"]

    def math_(op, a, b_, c=None):
        n = N.new("ShaderNodeMath")
        n.operation = op
        for i, v in enumerate((a, b_, c)):
            if v is None:
                continue
            if isinstance(v, (int, float)):
                n.inputs[i].default_value = v
            else:
                L.new(v, n.inputs[i])
        return n.outputs[0]

    def ramp(fac, stops, interp="CONSTANT"):
        n = N.new("ShaderNodeValToRGB")
        n.color_ramp.interpolation = interp
        els = n.color_ramp.elements
        while len(els) < len(stops):
            els.new(0.5)
        for e, (st, c) in zip(els, stops):
            e.position = st
            e.color = list(C.srgb_to_lin(c)) + [1.0]
        L.new(fac, n.inputs["Fac"])
        return n.outputs["Color"]

    def mul(a, c):
        n = N.new("ShaderNodeMix")
        n.data_type = "RGBA"
        n.blend_type = "MULTIPLY"
        n.inputs["Factor"].default_value = 1.0
        L.new(a, n.inputs[6])
        L.new(c, n.inputs[7])
        return n.outputs[2]
    sp = N.new("ShaderNodeSeparateXYZ")
    L.new(geo.outputs["Position"], sp.inputs[0])
    big = noise(0.16, (1, 1, 1))
    fine = noise(1.1, (1, 1, 1))
    z = math_("MULTIPLY_ADD", sp.outputs["X"], ROCK["tilt"], sp.outputs["Z"])
    z = math_("MULTIPLY_ADD", big, 3.4, z)
    z = math_("MULTIPLY_ADD", fine, 0.55, z)
    band = math_("FRACT", math_("DIVIDE", z, 2.7), 0.0)
    base = ramp(band, ROCK["band"])
    streak = ramp(noise(1.0, (1.5, 1.5, 0.16)), ROCK["streak"])
    blot = ramp(noise(2.6, (1, 1, 1.6), 4.0), [(0.0, (0.80, 0.80, 0.82)), (0.44, (1, 1, 1)), (0.60, (1.10, 1.07, 1.0))])
    col = mul(mul(base, streak), blot)
    L.new(col, emit.inputs["Color"])
    b.mats["caverock"] = m
    return m


def in_cave(b, s):
    X, Y = grid()
    bd = _body_d(X, Y) + _noise(X, Y, 3, 0.35) * 0.7
    d = _plan_d(X, Y)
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
    def ddy(X, Y):          # the drawn floor: the cave's own levels, and the cut climbing out to the land
        out = (_slot_d(X, Y) < 0.6) & (np.min([_shape_d(sh, X, Y) for sh in SHAPES], axis=0) > -0.05)
        return floor_dy(X, Y) + np.where(out, SINK - sunk(X, Y), 0.0)
    fdy = ddy(X, Y)
    near_dy = np.where(have, ddy(np.nan_to_num(nx_), np.nan_to_num(ny_)), 0.0)
    # (signed: rock round a sunken hall comes down with it, so the camera still sees its floor)
    lift = _blur(near_dy, 6) * np.where(back, np.clip((3.4 - dist) / 0.9, 0, 1),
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
        clear = np.where(sh & ~walk, np.minimum(clear, k * MPP_G * 1.4142 * 0.70 + fb), clear)
    # broken rock: the wall is made of blocks, each standing a little further in or out and higher or lower than the
    # next, with cracks between them and a ledge or two; big blocks first, small ones on top. The heights only ever go
    # down from what was allowed, so nothing new hides a floor
    bv, be = _cells(X, Y, 1.7, 41)
    sv, se = _cells(X, Y, 0.62, 43)
    whole = 1.0 - _smooth_wall(X, Y)
    capn = np.maximum(STUB + lift, clear)
    capn = np.minimum(capn, _blur(capn.clip(0, 9), 2) + 0.15)          # no lone slivers where the cut height jumps
    cap = np.minimum(cap, capn)
    tall = np.clip((cap - 1.2 - np.maximum(lift, 0)) / 1.6, 0, 1)
    cap = cap - tall * (0.75 * bv + 0.45 * sv)
    face = np.clip((1.9 - dist) / 0.5, 0, 1)                            # only near a passage: far rock is one flat dark cut
    crack_k = face * whole
    dw = np.maximum(dist - (0.30 * bv + 0.16 * sv) * whole, 0.0)                  # the foot steps in and out
    prof = 0.18 + np.maximum(lift, 0.0) + dw * 7.0
    ledge = 1.25 + 1.0 * bv + np.maximum(lift, 0.0)                     # a ledge partway up, at the block's own height
    prof = np.where((prof > ledge) & (whole > 0.5), np.maximum(ledge, prof - 1.6 - 0.8 * sv), prof)
    crack = 0.38 * np.clip(1.0 - be / 0.10, 0, 1) + 0.16 * np.clip(1.0 - se / 0.07, 0, 1)
    wall = np.minimum(cap, prof) - np.where(dist > 0.15, crack * crack_k * np.clip(np.minimum(cap, prof) - np.maximum(lift, 0.0), 0, 1), 0)
    wall = wall + np.where(dist > 0.3, _noise(X, Y, 11, 1.4) * 0.06 * face, 0)
    H = np.where(walk, 0.0, np.minimum(wall, cap))
    # the floor: broken and uneven (lumps, cracked slabs, a raised back chamber up a sloping passage, a wet hollow)
    rough = _noise(X, Y, 12, 0.7) * 0.07 + np.abs(_noise(X, Y, 13, 2.6)) * 0.05
    slabs = np.floor(_noise(X, Y, 14, 0.45) * 3.0) * 0.05                     # stepped slabs, a few cm each
    fv, fe = _cells(X, Y, 0.85, 47)                                            # flagstones that have tipped and split
    broken = np.clip(_noise(X, Y, 48, 0.35) * 1.4, 0, 1)
    slabs = slabs + broken * ((fv - 0.5) * 0.11 - 0.07 * np.clip(1.0 - fe / 0.06, 0, 1))
    edge_up = 0.16 * np.clip(1.0 + d / 0.45, 0, 1) * np.abs(_noise(X, Y, 49, 2.0))      # grit banked against the walls
    H = np.where(walk, 0.02 + fdy + rough + slabs + edge_up, H)
    for px, py, pr in POOLS:                                                   # the pools lie in real hollows
        pq = np.hypot(X - px, Y - py) + _noise(X, Y, 50, 0.9) * 0.16 - pr
        H = np.where(pq < 0.35, np.minimum(H, fdy + 0.10 * np.clip(pq / 0.35, 0, 1) - 0.05), H)
    # the pit: a dark shaft in the back chamber
    if PIT:
        pd = np.hypot(X - PIT[0], Y - PIT[1])
        H = np.where(pd < PIT[2], floor_dy(X, Y) - PIT[3] * np.clip((PIT[2] - pd) / 0.35, 0, 1), H)
    keep = bd < 0.6

    def mats(zc, slope, xc, yc):
        ms = [rock_mat(b), b.m("cap", CAP), b.m("cavefloor", FLOOR), b.m("pitdark", (0.04, 0.04, 0.05))]
        mi = np.zeros(zc.shape, int)
        dd = DD[jj_(yc), ii_(xc)]
        onfloor = dd < 0.05
        fd = floor_dy(xc, yc)
        top = np.maximum(LFT[jj_(yc), ii_(xc)], 0)
        deep_in = ND[jj_(yc), ii_(xc)] > 1.5
        # cut tops: dark section, with the block edges near a passage left as rock so the cut reads as broken
        mi = np.where(((slope < 0.7) & ~onfloor & ((zc > 2.6 + top) | (zc < 1.15 + top))) | (deep_in & (slope < 2.5)), 1, mi)
        # the floor: a paler trodden way down the middle, dark grit toward the walls, broken up by noise (he can read
        # where the passage goes)
        way = -np.min([_shape_d(sh, xc, yc) / max(0.6, (sh[5] if sh[0] == "s" else 1.6)) for sh in SHAPES + [SLOT, FLARE]], axis=0)
        way = way + _noise(xc, yc, 51, 1.1) * 0.14 + _noise(xc, yc, 52, 3.1) * 0.08
        mi = np.where((slope < 1.1) & onfloor, np.where(way > 0.62, 5, np.where(way > 0.30, 2, 6)), mi)
        mi = np.where(zc < floor_dy(xc, yc) - 0.4, 3, mi)                     # down the pit
        if PIT and DRESS is not None:                                          # (its lip broken by the rock, not by the grid)
            mi = np.where(np.hypot(xc - PIT[0], yc - PIT[1]) + _noise(xc, yc, 55, 1.6) * 0.10 < PIT[2] - 0.05, 3, mi)
        sc = np.min([_shape_d(sh, xc, yc) for sh in SCREE] + [np.full(xc.shape, 9.0)], axis=0) < 0.1
        mi = np.where(sc & onfloor, 4, mi)                                     # loose scree: paler, broken
        return ms + [b.m("scree", ROCK["scree"]), b.m("trodden", ROCK["trodden"]), b.m("grit", ROCK["grit"])], mi
    DD, LFT, ND = d, lift, dist

    def ii_(x):
        return np.clip(np.rint((x - X[0, 0]) / MPP_G).astype(int), 0, X.shape[1] - 1)

    def jj_(y):
        return np.clip(np.rint((y - Y[0, 0]) / MPP_G).astype(int), 0, X.shape[0] - 1)
    _mesh(b, X, Y, H, keep, mats, "cave")
    # standing water: the sunken hall's west end and the sump to the gallery (one surface, wade at the edges, swim
    # in the sump's deep middle)
    wd = np.min([_shape_d(sh[:-1], X, Y) for sh in WATER] + [np.full(X.shape, 9.0)], axis=0)
    surf = WATER[0][-1] if WATER else 0.0
    wet_k = (wd < 0.0) & (H < surf + 0.02)
    if wet_k.any():
        def wmats(zc, slope, xc, yc):
            dep = surf - floor_dy(xc, yc)
            return [b.m("water_sh", ROCK["water"][0]), b.m("water_dp", ROCK["water"][1])], np.where(dep > 0.9, 1, 0).astype(int)
        _mesh(b, X, Y, np.full(H.shape, surf), wet_k, wmats, "water")
    rng = random.Random(21)

    def fz(x, y):
        return float(floor_dy(np.array(x), np.array(y)))

    def on_floor(x, y, m=0.3):
        if min(float(_shape_d(sh2, np.array(x), np.array(y))) for sh2 in SHAPES) > -m:
            return False
        return all(math.hypot(x - bl[1], y - bl[2]) > bl[3] + 0.15 for bl in BLOCKS)

    # the still pool and the wet hollow by the crawl: water with an uneven shore, a broken pale crust of flowstone round
    # it, darker where it is deep (round 9: they were perfect circles)
    for px, py, pr in POOLS:
        pq = np.hypot(X - px, Y - py) + _noise(X, Y, 50, 0.9) * 0.16 - pr
        pz = float(floor_dy(np.array(px), np.array(py)))

        def pmats(zc, slope, xc, yc, px=px, py=py, pr=pr):
            q = np.hypot(xc - px, yc - py) + _noise(xc, yc, 50, 0.9) * 0.16 - pr
            crust = (q > -0.13) & (_noise(xc, yc, 53, 1.7) > -0.35)
            mi = np.where(q < -0.75, 2, np.where(q < -0.3, 1, 0))
            return [b.m("pool_edge", (0.13, 0.22, 0.23)), b.m("pool", (0.07, 0.15, 0.18)), b.m("pool_deep", (0.04, 0.10, 0.13)),
                    b.m("poolrim", (0.52, 0.47, 0.41))], np.where(crust, 3, mi)
        _mesh(b, X, Y, np.full(H.shape, pz + 0.02), pq < 0.06, pmats, "pool")
    if DRESS is not None:
        DRESS(b, fz, rng, on_floor)
        s["spots"] = []
        return s
    # the column, stalagmites in clusters (some broken off), fallen boulders, rubble along the walls
    stal = b.m("stal", (0.72, 0.62, 0.50))
    stal2 = b.m("stal2", (0.62, 0.53, 0.43))
    _flow(b, -2.2, 20.0, 0.0, 0.78, 0.40, 3.5, stal, 71)                      # the column, waisted and ribbed
    for (fx, fy, fr, fh) in ((-3.0, 19.7, 0.34, 0.8), (-1.4, 20.5, 0.28, 1.2), (-2.7, 20.7, 0.24, 0.5)):
        _flow(b, fx, fy, fz(fx, fy), fr, 0.05, fh, stal2, int(80 + fx * 10))
    spikes = [(3.0, 11.6, 1.1), (3.5, 11.2, 0.6), (2.6, 11.9, 0.4), (-4.0, 13.2, 0.9), (-4.4, 13.6, 0.5),
              (6.6, 14.8, 0.7), (7.6, 17.6, 1.3), (7.9, 18.2, 0.6), (-8.6, 30.5, 0.8), (-12.6, 25.5, 0.6),
              (-9.4, 26.8, 0.45), (-15.2, 29.2, 1.2), (-14.8, 30.0, 0.5), (0.9, 21.4, 0.9), (1.4, 21.1, 0.4),
              (-5.6, 17.0, 0.55), (-3.6, 22.6, 1.0)]
    for i, (x, y, h) in enumerate(spikes):
        broken = i % 4 == 3
        _flow(b, x, y, fz(x, y) - 0.05, 0.30 * (0.6 + h * 0.4), 0.13 if broken else 0.03, h * (0.55 if broken else 1.0),
              stal if i % 3 else stal2, 300 + i)
    for k, bl in enumerate(BLOCKS[4:12]):                     # the boulders
        x, y, r = bl[1], bl[2], bl[3]
        low = k == 4                                           # the one in front of the crystals lies flat
        _boulder(b, x, y, fz(x, y) - 0.1, r * (0.95 if low else 1.15), (0.50, 0.41, 0.32), 600 + k, 0.45 if low else 0.85)
        for j in range(4):                                     # chips round its foot
            a2 = rng.uniform(0, 6.28)
            xx, yy = x + math.cos(a2) * (r + 0.25), y + math.sin(a2) * (r + 0.25)
            _rock(b, xx, yy, fz(xx, yy), rng.uniform(0.07, 0.16), (0.50, 0.41, 0.33), 650 + k * 8 + j)
    n_rub = 0
    for k in range(520):
        if n_rub >= 130:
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
    for k in range(30):
        x = rng.uniform(BODY[0] + 2, BODY[2] - 2)
        y = rng.uniform(9, BODY[3] - 2)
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
    # (12-30: the cuts themselves are worked into the drawn rock by the game's tools/cave_glow.py)
    gx, gy = -11.0 + 4.55 * 0.70711, 29.0 + 4.55 * 0.70711
    gz = 1.2 + 1.55
    b.lamps.append([round(gx - 0.8, 2), round(gy - 0.8, 2), round(gz, 2), 0.55, GLYPH[0], GLYPH[1], GLYPH[2]])
    # glowing fungus along the main chamber's back walls (light the room cyan), blue crystals in the back chamber
    for (cx, cy, n) in ((5.2, 21.0, 7), (-3.6, 21.2, 6), (7.4, 14.2, 5), (0.6, 21.6, 5)):
        z0 = fz(cx, cy - 0.8)
        _fungus(b, cx, cy, z0, n, rng)
        b.lamps.append([round(cx, 2), round(cy - 0.8, 2), round(z0 + 1.0, 2), 0.8, FUNGUS[0], FUNGUS[1], FUNGUS[2]])
    for k, (cx, cy) in enumerate(((-14.6, 27.6), (-8.2, 31.8), (-12.0, 32.8), (-14.8, 30.4))):
        _crystals(b, cx, cy, 1.2, 40 + k)
        b.lamps.append([round(cx + 0.6, 2), round(cy - 0.6, 2), round(1.2 + 0.8, 2), 0.9, CRYSTAL[0], CRYSTAL[1], CRYSTAL[2]])
    _round8_props(b, fz, rng, on_floor)
    s["spots"] = []
    return s


def _round8_props(b, fz, rng, on_floor):
    """round 8: the look-alike junctions, the scree, the rope drop, the survey party's last camp, the hidden chamber"""
    stal = b.m("stal", (0.72, 0.62, 0.50))
    stal2 = b.m("stal2", (0.62, 0.53, 0.43))
    paint = b.m("oldpaint", (0.58, 0.20, 0.12))
    rust = b.m("rust", (0.42, 0.24, 0.14))
    wood = b.m("oldwood", (0.36, 0.28, 0.20))
    cloth = b.m("tentcloth", (0.46, 0.40, 0.30))
    metal = b.m("oldmetal", (0.36, 0.37, 0.38))

    def spike(x, y, h, broken, m):
        _flow(b, x, y, fz(x, y) - 0.05, 0.30 * (0.6 + h * 0.4), 0.13 if broken else 0.03, h * (0.55 if broken else 1.0), m,
              int(abs(x * 37 + y * 11)))

    def arrow(x, y, z, ang):
        """a red arrow painted on the rock, pointing ang (radians, 0 = east) along the wall. Dabs of old paint laid on the
        rock face itself (found by looking north-east, as the picture does), so a bulge never swallows it"""
        dg = bpy.context.evaluated_depsgraph_get()
        ax, ay = math.cos(ang), math.sin(ang)
        look = Vector((0.7071, 0.7071, 0.0))
        dabs = [(-0.45 + 0.9 * k / 9.0, 0.0) for k in range(10)]
        for k in range(1, 5):                                  # the head: two strokes back from the tip
            dabs += [(0.45 - 0.085 * k, 0.085 * k), (0.45 - 0.085 * k, -0.085 * k)]
        hits = 0
        for i, (u, w) in enumerate(dabs):
            if i in (3, 13):                                   # flaked off
                continue
            at = Vector((x + ax * u, y + ay * u, z + w))
            hit, loc, nor, _i, _o, _m = bpy.context.scene.ray_cast(dg, at - look * 2.4, look, distance=5.0)
            if not hit:
                continue
            hits += 1
            ob = b.box(tuple(loc - look * 0.02), (0.15, 0.05, 0.13), paint, rot=math.radians(-45))
            ob.rotation_euler = (0.0, 0.0, math.atan2(nor.y, nor.x) + math.pi / 2)
        print("arrow", round(x, 1), round(y, 1), "dabs on rock", hits)

    # the two junctions look alike: a broken stalagmite pair off-centre, a small cairn, a red arrow on the back wall.
    # A's arrow points up the passage (right); B's points into its blind crawl (the survey party got lost here too)
    for (jx, jy) in ((-7.3, 21.8), (14.5, 26.5)):
        spike(jx + 0.9, jy - 0.7, 1.0, True, stal)
        spike(jx + 1.2, jy - 0.4, 0.5, False, stal2)
        for k in range(5):
            _rock(b, jx - 0.8 + rng.uniform(-0.1, 0.1), jy + 0.2 + rng.uniform(-0.1, 0.1),
                  fz(jx - 0.8, jy + 0.2) + k * 0.13, 0.17 - k * 0.025, (0.52, 0.44, 0.36), 900 + k + int(jx * 10))
    arrow(-6.2, 23.7, fz(-6.2, 23.7) + 1.3, math.radians(135))
    arrow(15.8, 28.3, fz(15.8, 28.3) + 1.3, math.radians(-60))
    # the scree: loose stones down the slope
    for k in range(90):
        t = rng.random()
        x = 19.6 + (21.4 - 19.6) * t + rng.uniform(-1.1, 1.1)
        y = 27.6 + (32.4 - 27.6) * t + rng.uniform(-0.6, 0.6)
        if on_floor(x, y, 0.1):
            _rock(b, x, y, fz(x, y), rng.uniform(0.05, 0.2), (0.55, 0.47, 0.38) if k % 2 else (0.47, 0.40, 0.33), 1000 + k)
    # the rope drop: an old iron stake on the ledge's lip and a frayed rope end
    b.cyl((21.0, 35.9, fz(21.0, 35.9) + 0.25), 0.05, 0.5, rust, segs=8)
    ob = b.cyl((21.0, 36.3, fz(21.0, 35.9) - 0.4), 0.03, 1.4, b.m("oldrope", (0.55, 0.45, 0.28)), segs=6)
    ob.rotation_euler = (math.radians(18), 0.0, 0.0)
    # the survey party's last camp (2209) on the hall's dry east bank: a collapsed tent, crates, a bedroll, a dead
    # lantern, a survey tripod still standing, a ring of stones round old ashes
    cx, cy = CAMP
    z0 = fz(cx, cy)
    ob = b.box((21.0, 42.2, z0 + 0.22), (1.9, 1.5, 0.08), cloth, rot=0.5)          # the tent, flat on the ground now
    ob.rotation_euler = (math.radians(12), 0.0, 0.5)
    ob = b.box((21.3, 41.7, z0 + 0.12), (1.8, 0.9, 0.08), cloth, rot=0.5)
    ob.rotation_euler = (math.radians(-18), 0.0, 0.5)
    ob = b.cyl((20.3, 42.9, z0 + 0.3), 0.03, 1.0, metal, segs=6)
    ob.rotation_euler = (math.radians(60), 0.0, 0.3)
    # their survey beacon, still blinking amber on its last cells: the one light down here, so the camp reads
    beacon = b.m("beacon", (1.0, 0.62, 0.22))
    b.box((19.9, 42.6, z0 + 0.12), (0.22, 0.16, 0.24), metal, rot=0.4)
    b.cyl((19.9, 42.6, z0 + 0.3), 0.05, 0.1, beacon, segs=10, glow=True)
    b.lamps.append([19.9, 42.6, round(z0 + 0.5, 2), 0.7, 1.0, 0.62, 0.22])
    b.box((19.0, 43.9, z0 + 0.25), (0.8, 0.55, 0.5), b.m("crate2209", (0.40, 0.42, 0.36)), rot=0.2)
    b.box((19.3, 44.3, z0 + 0.62), (0.55, 0.4, 0.26), b.m("crate2209", (0.40, 0.42, 0.36)), rot=0.6)
    b.box((19.6, 43.2, z0 + 0.14), (0.42, 0.3, 0.28), metal, rot=-0.3)                 # the survey case
    b.box((18.3, 41.6, z0 + 0.06), (1.8, 0.6, 0.1), b.m("bedroll", (0.30, 0.34, 0.40)), rot=0.15)
    ob = b.cyl((18.9, 42.7, z0 + 0.12), 0.11, 0.3, rust, segs=10, axis="X")
    ob.rotation_euler = (0.0, math.pi / 2, 1.1)
    for k in range(3):                                                            # the tripod
        a2 = k * 2.094
        ob = b.cyl((17.6 + math.cos(a2) * 0.25, 43.6 + math.sin(a2) * 0.25, z0 + 0.6), 0.025, 1.25, metal, segs=6)
        ob.rotation_euler = (math.sin(a2) * 0.35, -math.cos(a2) * 0.35, 0.0)
    b.box((17.6, 43.6, z0 + 1.25), (0.3, 0.2, 0.16), metal)
    for k in range(9):
        a2 = k * 0.698
        _rock(b, 18.6 + math.cos(a2) * 0.45, 40.2 + math.sin(a2) * 0.45, fz(18.6, 40.2), 0.12, (0.30, 0.27, 0.25), 1200 + k)
    b.cyl((18.6, 40.2, fz(18.6, 40.2) + 0.03), 0.32, 0.02, b.m("ash", (0.18, 0.17, 0.17)), segs=14)
    # the hidden chamber past the squeeze: eight standing stones in a ring round a flat black disc, the big glyph ring
    # on its far wall, a dull plate of metal no one on this world made
    gl = b.m("glyph", GLYPH)
    for k in range(8):
        a2 = k * 0.7854 + 0.3
        x, y = -8.5 + 1.9 * math.cos(a2), 43.6 + 1.9 * math.sin(a2)
        h = 0.9 + (k % 3) * 0.25
        ob = b.box((x, y, fz(x, y) + h / 2), (0.32, 0.22, h), b.m("standing", (0.50, 0.44, 0.40)), rot=a2)
    b.cyl((-8.5, 43.6, fz(-8.5, 43.6) + 0.02), 0.9, 0.03, b.m("blackdisc", (0.03, 0.03, 0.04)), segs=32)
    gx, gy = -8.5 + 3.15 * 0.70711, 43.6 + 3.15 * 0.70711
    gz = fz(-8.5, 43.6) + 1.8
    b.lamps.append([round(gx - 1.0, 2), round(gy - 1.0, 2), round(gz, 2), 0.45, GLYPH[0], GLYPH[1], GLYPH[2]])
    ob = b.box((-7.0, 42.3, fz(-7.0, 42.3) + 0.04), (0.7, 0.5, 0.04), b.m("oldplate", (0.52, 0.54, 0.58)), rot=0.7)
    # pale fungus in the gallery (a little light half way round the loop), nothing in the deep parts
    for (fx, fy, n) in ((6.6, 36.8, 6), (2.0, 36.9, 4)):
        z0 = fz(fx, fy - 0.8)
        _fungus(b, fx, fy, z0, n, rng)
        b.lamps.append([round(fx, 2), round(fy - 0.8, 2), round(z0 + 1.0, 2), 0.6, FUNGUS[0], FUNGUS[1], FUNGUS[2]])
    # stalagmites and boulders along the new passages
    for (x, y, h) in ((11.8, 24.9, 0.8), (9.2, 31.6, 1.1), (9.6, 32.1, 0.5), (3.2, 32.2, 0.7), (16.4, 38.4, 1.4),
                      (22.8, 43.6, 0.9), (13.0, 44.2, 0.7), (-10.6, 41.4, 0.6)):
        if on_floor(x, y, 0.2):
            spike(x, y, h, rng.random() < 0.3, stal if rng.random() < 0.6 else stal2)


# the walk-in plan: bounding box (for the dither swap), the shapes the game walks on, the mouth as the door
T.INSIDE["town_cave"] = {"inner": [BODY[0], BODY[1], BODY[2], BODY[3]], "walls": [BODY[0], BODY[1], BODY[2], BODY[3]],
                         "floor": 0.0, "back": BACK, "doors": [[0.0, 2.9]], "replace": True, "top": True, "cave": True,
                         "shapes": SHAPES, "slot": SLOT, "flare": FLARE, "mouth_y": MOUTH_Y, "blocks_c": BLOCKS, "pit": PIT, "levels": LEVELS,
                         "drops": DROPS, "water": WATER, "scree": SCREE, "squeeze": SQUEEZE, "deep": DEEP, "camp": CAMP,
                         "body": BODY, "body_r": BODY_R, "cut_dy": -LIFT, "fn": in_cave,
                         "sink": SINK, "out_dy": -OUT_LIFT, "out_c": [(OUT[0] + OUT[2]) / 2, (OUT[1] + OUT[3]) / 2], "rocks": out_solids(),
                         "out_centre": [(OUT[0] + OUT[2]) / 2, (OUT[1] + OUT[3]) / 2], "cut_size": [BODY[2] - BODY[0], BODY[3] - BODY[1]]}
T.KINDS["town_cave"] = (k_cave, ["landmark", "cave", "enter", "climb"], OUT[2] - OUT[0], OUT[3] - OUT[1])
# the piece is placed at its footprint centre: the layout's origin (the slot mouth) sits at -centre
CENTRE = [(BODY[0] + BODY[2]) / 2, (BODY[1] + BODY[3]) / 2]
T.INSIDE["town_cave"]["centre"] = CENTRE


if __name__ == "__main__":
    T.main()
