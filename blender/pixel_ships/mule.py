"""V3's small ship: the Aurel "Mule" (Grigor 12-29: "I have a small ship ... Can we put that small ship in? ... And work
on that interior"). The look he approved for Version 1 (12-09, live v225): white hexagon-panelled hull, dark spine, tail
engine with twin fins, delta wing, engine pods on the wing tips and cheeks, two seats behind each other under a thin
bubble canopy. ~17 m, hold + cabin + cockpit, ramp under the engine.

  python3 blender/pixel_ships/mule.py <out: godot-game/game/pixel/ships> [parked|cut|fly|lean|all]

Same passes and colour rules as blender/pixel_town/town.py (colour x occlusion, view normal, height, glow in nh alpha).
Game axes: X east (her nose), Y north (= game -z, her left), Z up; origin on the ground under the middle of her.
  parked  mule_landed (ramp down), mule_ramp1, mule_ramp2 (moving), mule_shut, mule_pods1, mule_pods2 (pods swinging down)
          + the straight-down height card
  cut     the walk-in cutaway (roof off, near wall low, all three rooms)
  fly     mule_fly: hover / lift / swing / cruise, 17 headings each (the other 15 are mirrored)
  lean    mule_lean: nose down / nose up / bank for hover, lift and cruise
"""
import json
import math
import os
import random
import sys

import bpy
import bmesh  # noqa: F401
import numpy as np
from mathutils import Vector, Matrix
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "pixel_critters"))
sys.path.insert(0, os.path.join(HERE, "..", "pixel_town"))
import critters as C  # noqa: E402
import town as T  # noqa: E402

SS = 3
PITCH = 35.0
DECK = 1.4
RANGE = 24.0            # parked pictures: height span of the B channel (as the town pieces)
FLY_RANGE = 16.0
FLY_MPP = 0.12
LEAN_MPP = 0.17

WHITE = (0.86, 0.865, 0.85)
WHITE2 = (0.70, 0.71, 0.71)
UNDER = (0.40, 0.42, 0.45)
DARK = (0.20, 0.215, 0.24)
DARK2 = (0.28, 0.30, 0.33)
BLACK = (0.08, 0.085, 0.10)
STEEL = (0.58, 0.60, 0.62)
CYAN = (0.55, 0.90, 1.0)
FLOOR = (0.36, 0.39, 0.43)
SLATE = (0.40, 0.47, 0.55)
WALL = (0.74, 0.77, 0.79)
WALL2 = (0.62, 0.66, 0.69)
SEAT = (0.19, 0.25, 0.34)
BLUE = (0.25, 0.37, 0.50)
AMBER = (0.98, 0.70, 0.32)
ORANGE = (0.86, 0.45, 0.16)
RED = (0.86, 0.16, 0.12)
GREEN = (0.20, 0.78, 0.36)


# ------------------------------------------------------------------ materials
_HEX = None


def hex_image():
    """hexagon panels, tileable: thin dark seams, every panel its own faint tone, a few replaced darker ones"""
    global _HEX
    if _HEX and _HEX.name in bpy.data.images:
        return _HEX
    H = 0.80
    w = math.sqrt(3) * H
    nx, ny = 5, 4
    TW, TH = nx * w, ny * 3 * H
    px = 0.0125
    W, Hh = int(TW / px), int(TH / px)
    xs = (np.arange(W) + 0.5) / W * TW
    ys = (np.arange(Hh) + 0.5) / Hh * TH
    X, Y = np.meshgrid(xs, ys)
    best = np.full(X.shape, 1e9)
    second = np.full(X.shape, 1e9)
    tone = np.ones(X.shape)
    rng = random.Random(112)
    tones = {}
    for row in range(-1, ny * 2 + 1):
        for col in range(-1, nx + 1):
            key = (row % (ny * 2), col % nx)
            if key not in tones:
                tones[key] = 0.80 if rng.random() < 0.09 else rng.uniform(0.95, 1.03)
            cx = col * w + (w / 2 if row % 2 else 0.0)
            cy = row * 1.5 * H
            d = np.hypot(X - cx, Y - cy)
            nearer = d < best
            second = np.where(nearer, best, np.minimum(second, d))
            best = np.where(nearer, d, best)
            tone = np.where(nearer, tones[key], tone)
    seam = (second - best) < 0.075
    v = np.where(seam, 0.62, tone)
    buf = np.ones((Hh, W, 4), np.float32)
    buf[..., :3] = np.clip(v, 0, 1.03)[..., None]
    im = bpy.data.images.new("hex", W, Hh, float_buffer=True, is_data=True)
    im.pixels.foreach_set(buf.ravel())
    im.update()
    im["tile"] = (TW, TH)
    _HEX = im
    return im


def paint(b, key, rgb, wear=0.25, hexed=False, dust=0.0, glass=0.0):
    """C.mat plus wear: soft grime noise in the ship's own space (it turns with her), hexagon panels, dust low down"""
    if key in b.mats:
        return b.mats[key]
    m = b.m(key, rgb)
    nt = m.node_tree
    N, L = nt.nodes, nt.links
    ems = [n for n in N if n.type == "EMISSION"]
    e = next(x for x in ems if x.inputs["Color"].links and x.inputs["Color"].links[0].from_node.type == "RGB")
    out = e.inputs["Color"].links[0].from_socket
    tc = N.new("ShaderNodeTexCoord")
    tc.object = b.root

    def mul(a, fac_sock):
        mx = N.new("ShaderNodeVectorMath")
        mx.operation = "SCALE"
        L.new(a, mx.inputs[0])
        L.new(fac_sock, mx.inputs["Scale"])
        return mx.outputs[0]

    if hexed:
        im = hex_image()
        mp = N.new("ShaderNodeMapping")
        tw, th = im["tile"]
        mp.inputs["Scale"].default_value = (1 / tw, 1 / tw, 1 / tw)
        L.new(tc.outputs["Object"], mp.inputs[0])
        it = N.new("ShaderNodeTexImage")
        it.image = im
        it.projection = "BOX"
        it.projection_blend = 0.0
        it.interpolation = "Closest"
        L.new(mp.outputs[0], it.inputs[0])
        sp = N.new("ShaderNodeSeparateColor")
        L.new(it.outputs["Color"], sp.inputs[0])
        out = mul(out, sp.outputs[0])
    if wear > 0:
        for sc, amt in ((0.55, wear * 0.7), (2.6, wear * 0.5)):
            nz = N.new("ShaderNodeTexNoise")
            nz.inputs["Scale"].default_value = sc
            nz.inputs["Detail"].default_value = 3.0
            L.new(tc.outputs["Object"], nz.inputs["Vector"])
            mr = N.new("ShaderNodeMapRange")
            mr.inputs["From Min"].default_value = 0.40
            mr.inputs["From Max"].default_value = 0.68
            mr.inputs["To Min"].default_value = 1.0
            mr.inputs["To Max"].default_value = 1.0 - amt
            L.new(nz.outputs[0], mr.inputs["Value"])
            out = mul(out, mr.outputs[0])
    if dust > 0:
        sx = N.new("ShaderNodeSeparateXYZ")
        L.new(tc.outputs["Object"], sx.inputs[0])
        mr = N.new("ShaderNodeMapRange")
        mr.inputs["From Min"].default_value = 0.9
        mr.inputs["From Max"].default_value = 2.3
        mr.inputs["To Min"].default_value = dust
        mr.inputs["To Max"].default_value = 0.0
        L.new(sx.outputs["Z"], mr.inputs["Value"])
        mx = N.new("ShaderNodeMix")
        mx.data_type = "RGBA"
        L.new(mr.outputs[0], mx.inputs["Factor"])
        L.new(out, mx.inputs["A"])
        mx.inputs["B"].default_value = list(C.srgb_to_lin((0.56, 0.45, 0.33))) + [1.0]
        out = mx.outputs["Result"]
    L.new(out, e.inputs["Color"])
    if glass > 0:                     # see-through in the colour pass only (the seats show under the tint)
        tr = N.new("ShaderNodeBsdfTransparent")
        ms = N.new("ShaderNodeMixShader")
        ms.inputs[0].default_value = glass
        tgt = e.outputs[0].links[0].to_socket
        L.new(e.outputs[0], ms.inputs[1])
        L.new(tr.outputs[0], ms.inputs[2])
        L.new(ms.outputs[0], tgt)
    return m


# ------------------------------------------------------------------ shapes
def mesh(b, name, verts, faces, m, parent=None, glow=False, smooth=0.0):
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(v) for v in verts], [], faces)
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(m)
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    if smooth > 0:
        bpy.context.view_layer.objects.active = ob
        ob.select_set(True)
        bpy.ops.object.shade_smooth_by_angle(angle=math.radians(smooth))
        ob.select_set(False)
    C.attach(ob, parent or b.root)
    if glow:
        b.glow.append(ob)
    return ob


def sym(half):
    """half profile [(y, z) bottom .. top] -> closed loop"""
    return [(y, z) for y, z in half] + [(-y, z) for y, z in reversed(half)]


def loft(b, name, secs, m, parent=None, smooth=0.0, glow=False):
    """closed profiles [(x, [(y, z)...])...] joined and capped = a solid"""
    n = len(secs[0][1])
    V = [(x, y, z) for x, p in secs for y, z in p]
    F = []
    for i in range(len(secs) - 1):
        for j in range(n):
            k = (j + 1) % n
            F.append((i * n + j, i * n + k, (i + 1) * n + k, (i + 1) * n + j))
    F.append(tuple(range(n)))
    F.append(tuple((len(secs) - 1) * n + j for j in range(n)))
    return mesh(b, name, V, F, m, parent, glow, smooth)


def prism(b, name, pts, z0, z1, m, parent=None, glow=False):
    """a flat plan outline [(x, y)...] with thickness; z0 / z1 numbers or functions of (x, y)"""
    f0 = z0 if callable(z0) else (lambda x, y: z0)
    f1 = z1 if callable(z1) else (lambda x, y: z1)
    n = len(pts)
    V = [(x, y, f0(x, y)) for x, y in pts] + [(x, y, f1(x, y)) for x, y in pts]
    F = [tuple(range(n)), tuple(range(n, 2 * n))] + [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)]
    return mesh(b, name, V, F, m, parent, glow)


def boolean(obs, cutters, keep=False):
    for ob in obs:
        for c in cutters:
            md = ob.modifiers.new("cut", "BOOLEAN")
            md.operation = "DIFFERENCE"
            md.object = c
            md.solver = "EXACT"
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    gone = []
    for ob in obs:
        me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
        ob.modifiers.clear()
        ob.data = me
        if len(me.polygons) == 0:
            gone.append(ob)
    if not keep:
        for c in cutters:
            bpy.data.objects.remove(c, do_unlink=True)
    return gone


def bx(b, x0, x1, y0, y1, z0, z1, m, glow=False, parent=None):
    ob = b.box(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), (abs(x1 - x0), abs(y1 - y0), abs(z1 - z0)), m, glow=glow)
    if parent is not None:
        C.attach(ob, parent)
    return ob


def rbox(b, x0, x1, y0, y1, z0, z1, m, r=0.05, parent=None):
    """a box with softened edges"""
    ob = bx(b, x0, x1, y0, y1, z0, z1, m, parent=parent)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    me = ob.data
    s = ob.scale.copy()
    for v in me.vertices:
        v.co = Vector((v.co.x * s.x, v.co.y * s.y, v.co.z * s.z))
    ob.scale = (1, 1, 1)
    md = ob.modifiers.new("bev", "BEVEL")
    md.width = r
    md.segments = 2
    bpy.ops.object.modifier_apply(modifier="bev")
    return ob


# ------------------------------------------------------------------ her hull
FUS = [(1.45, 1.00), (2.00, 1.55), (2.14, 2.40), (1.86, 3.50), (0.95, 4.02)]
TAIL = [(1.45, 1.05), (1.95, 1.55), (2.06, 2.40), (1.78, 3.46), (0.95, 3.95)]
NOSE = [(1.8, [(1.45, 1.00), (2.00, 1.55), (2.14, 2.40), (1.86, 3.42)]),
        (3.2, [(1.28, 1.08), (1.78, 1.62), (1.94, 2.38), (1.62, 3.26)]),
        (4.8, [(0.92, 1.28), (1.36, 1.80), (1.52, 2.36), (1.20, 2.98)]),
        (6.4, [(0.48, 1.62), (0.78, 1.98), (0.92, 2.32), (0.68, 2.68)]),
        (7.6, [(0.14, 2.04), (0.26, 2.18), (0.32, 2.32), (0.22, 2.46)]),
        (8.05, [(0.05, 2.22), (0.08, 2.27), (0.10, 2.32), (0.07, 2.37)])]
CAN = [(1.75, 1.42, 3.42, 4.22), (3.0, 1.32, 3.30, 4.34), (4.6, 0.98, 3.02, 3.92), (6.0, 0.60, 2.76, 3.18), (6.8, 0.30, 2.58, 2.74)]
AIR = [(-7.4, [(1.62, DECK - 0.10), (1.82, 1.85), (1.90, 2.40), (1.66, 3.36), (0.85, 3.82)]),
       (1.72, [(1.62, DECK - 0.10), (1.82, 1.85), (1.90, 2.40), (1.66, 3.36), (0.85, 3.82)])]
AIR2 = [(1.60, [(1.40, DECK - 0.10), (1.70, 1.85), (1.86, 2.40), (1.44, 3.36), (1.38, 4.6)]),
        (3.2, [(1.15, DECK - 0.10), (1.56, 1.85), (1.70, 2.40), (1.30, 3.24), (1.24, 4.6)]),
        (4.8, [(0.78, DECK - 0.02), (1.14, 1.90), (1.28, 2.36), (0.96, 2.98), (0.92, 4.6)]),
        (5.9, [(0.40, 1.80), (0.60, 2.05), (0.72, 2.34), (0.60, 2.78), (0.56, 4.6)])]
WING_Z = lambda x, y: 2.62 - (abs(y) - 1.9) * 0.17      # noqa: E731  top skin, drooping outward


def hull(b):
    white = paint(b, "hull", WHITE, wear=0.22, hexed=True, dust=0.55)
    main = loft(b, "hull", [(-7.0, sym(TAIL)), (-6.0, sym(FUS)), (1.8, sym(FUS))], white)
    nose = loft(b, "nose", [(x, sym(p)) for x, p in NOSE], white)
    blk = b.m("airm", BLACK)
    a1 = loft(b, "a1", [(x, sym(p)) for x, p in AIR], blk)
    a2 = loft(b, "a2", [(x, sym(p)) for x, p in AIR2], blk)
    boolean([main, nose], [a1, a2])
    # dark belly keel, waist trim, nose cap with its sensor eye
    dk = paint(b, "dark", DARK, wear=0.3, dust=0.4)
    loft(b, "keel", [(-6.6, sym([(1.0, 0.86), (1.42, 1.02)])), (3.0, sym([(0.9, 0.92), (1.25, 1.10)])), (6.0, sym([(0.3, 1.44), (0.5, 1.58)]))], dk)
    rbox(b, 7.55, 8.3, -0.13, 0.13, 2.18, 2.46, dk, 0.05)
    bx(b, 8.28, 8.33, -0.07, 0.07, 2.27, 2.38, b.m("eye", CYAN), glow=True)
    # nose tip dark cone panel + pitot
    b.line((7.9, 0.22, 2.3), (8.9, 0.22, 2.3), 0.025, b.m("steel", STEEL))
    return [main, nose]


def canopy(b):
    gl = paint(b, "glass", (0.16, 0.27, 0.36), wear=0.0, glass=0.42)
    fr = paint(b, "frame", DARK, wear=0.1)
    out = []

    def bub(sw, sy, top):
        h = top - sy
        return [(sw, sy), (sw * 0.93, sy + h * 0.42), (sw * 0.62, sy + h * 0.84), (0.0, top)]
    V, n = [], 7
    secs = []
    for x, sw, sy, top in CAN:
        half = bub(sw, sy, top)
        p = half + [(-y, z) for y, z in reversed(half[:-1])]
        secs.append((x, p))
        V += [(x, y, z) for y, z in p]
    F = []
    for i in range(len(secs) - 1):
        for j in range(n - 1):
            F.append((i * n + j, i * n + j + 1, (i + 1) * n + j + 1, (i + 1) * n + j))
    out.append(mesh(b, "canopy", V, F, gl, smooth=35))
    # a pale glint along the top of the bubble, frames: sills, spine, two hoops, the front lip
    for i in range(len(secs) - 1):
        for j, r in ((0, 0.07), (6, 0.07), (3, 0.045)):
            a, c = secs[i], secs[i + 1]
            out.append(b.line((a[0], a[1][j][0], a[1][j][1]), (c[0], c[1][j][0], c[1][j][1]), r, fr))
    for i, r in ((0, 0.09), (1, 0.05), (2, 0.055), (4, 0.06)):
        for j in range(n - 1):
            x, p = secs[i]
            out.append(b.line((x, p[j][0], p[j][1]), (x, p[j + 1][0], p[j + 1][1]), r, fr))
    gt = b.m("glint", (0.80, 0.92, 0.97))
    for i in (1, 2):
        a, c = secs[i], secs[i + 1]
        pa = Vector((a[0] + 0.25, -a[1][1][0] * 0.86, a[1][1][1] + 0.20))
        pc = Vector((c[0] - 0.25, -c[1][1][0] * 0.90, c[1][1][1] + 0.14))
        out.append(b.line(pa, pa.lerp(pc, 0.62), 0.035, gt))
    return out


def spine(b):
    dk = paint(b, "spine", DARK2, wear=0.35)
    dk2 = paint(b, "spine2", DARK, wear=0.2)
    st = b.m("steel", STEEL)

    def hump(x, w, z0, z1):
        return (x, sym([(w, z0), (w * 0.95, z1 - 0.2), (w * 0.6, z1)]))
    loft(b, "hump", [hump(1.75, 0.62, 3.9, 4.22), hump(-0.8, 0.80, 3.85, 4.50), hump(-4.4, 0.86, 3.85, 4.56), hump(-6.6, 0.80, 3.8, 4.5)], dk)
    # vents, a dorsal hatch with a grab rail, sensor dome, whip aerials
    for x in (-5.6, -5.25, -4.9):
        bx(b, x, x + 0.16, -0.42, 0.42, 4.54, 4.60, dk2)
    rbox(b, -3.9, -2.7, -0.42, 0.42, 4.52, 4.62, paint(b, "white_s", WHITE, wear=0.3), 0.04)
    bx(b, -3.4, -3.2, -0.12, 0.12, 4.62, 4.66, dk2)
    b.dome((-1.5, 0, 4.50), 0.26, 0.24, paint(b, "white_s", WHITE, wear=0.3), segs=14)
    b.line((-0.6, 0.3, 4.4), (-0.95, 0.42, 5.5), 0.022, st)
    b.line((-0.8, -0.3, 4.4), (-1.05, -0.36, 5.1), 0.022, st)
    for x in (0.2, 0.9):
        bx(b, x, x + 0.45, -0.24, 0.24, 4.30, 4.42, dk2)


def burn(b):
    """engines cold on the ground, blue when they run"""
    return b.m("burn", CYAN if b.hot else (0.16, 0.18, 0.21))


def engine(b):
    dk = paint(b, "dark", DARK, wear=0.3, dust=0.4)
    d2 = paint(b, "spine", DARK2, wear=0.35)
    wh = paint(b, "fin", WHITE, wear=0.25, hexed=True)
    st = paint(b, "steelw", STEEL, wear=0.4)
    loft(b, "eng", [(-8.35, sym([(1.05, 3.66), (1.30, 3.95), (1.25, 4.45), (0.95, 4.72)])),
                    (-7.4, sym([(1.45, 3.52), (1.62, 3.9), (1.58, 4.5), (1.25, 4.80)])),
                    (-6.1, sym([(1.45, 3.50), (1.62, 3.85), (1.55, 4.35), (1.15, 4.62)]))], dk)
    b.cyl((-8.45, 0, 4.18), 0.52, 0.5, st, segs=20, axis="X")
    b.cyl((-8.72, 0, 4.18), 0.46, 0.06, b.m("nozz", BLACK), segs=20, axis="X")
    b.cyl((-8.74, 0, 4.18), 0.30, 0.06, burn(b), segs=16, glow=b.hot, axis="X")
    for x in (-7.8, -7.45, -7.1):
        bx(b, x, x + 0.14, -1.0, 1.0, 4.76, 4.83, d2)
    for sd in (1, -1):
        y0, c = sd * 1.42, sd * 0.62
        q = [(-8.45, y0, 4.45), (-6.0, y0, 4.45), (-7.75, y0 + c, 6.45), (-8.95, y0 + c, 6.45)]
        V = [(x, y - 0.07, z) for x, y, z in q] + [(x, y + 0.07, z) for x, y, z in q]
        F = [(0, 1, 2, 3), (4, 5, 6, 7)] + [(i, (i + 1) % 4, 4 + (i + 1) % 4, 4 + i) for i in range(4)]
        mesh(b, "fin", V, F, wh)
        # dark rudder strip + tip cap with the tail light
        q2 = [(-8.50, y0 - sd * 0.01, 4.55), (-8.05, y0, 4.55), (-8.62, y0 + c, 6.35), (-9.0, y0 + c, 6.35)]
        V = [(x, y - 0.09, z) for x, y, z in q2] + [(x, y + 0.09, z) for x, y, z in q2]
        sl = paint(b, "slate", SLATE, wear=0.3)
        mesh(b, "rud", V, F, sl)
        bx(b, -9.05, -7.7, y0 + c - 0.09, y0 + c + 0.09, 6.36, 6.5, sl)
        bx(b, -9.12, -9.02, y0 + c - 0.06, y0 + c + 0.06, 6.38, 6.5, b.m("tail_l", RED), glow=True)


def wings(b):
    wh = paint(b, "wing", WHITE, wear=0.25, hexed=True)
    un = paint(b, "under", UNDER, wear=0.3)
    dk = paint(b, "dark", DARK, wear=0.3, dust=0.4)
    cy = b.m("cyl", CYAN)
    out = []
    for sd in (1, -1):
        pl = [(1.3, 1.85), (0.2, 2.65), (-2.9, 5.55), (-5.0, 5.75), (-5.2, 4.6), (-6.9, 3.1), (-6.9, 1.7)]
        pts = [(x, sd * y) for x, y in pl]
        out.append(prism(b, "wingt", pts, lambda x, y: WING_Z(x, y) - 0.10, WING_Z, wh))
        out.append(prism(b, "wingu", [(x * 0.985 - 0.05, y) for x, y in pts], lambda x, y: WING_Z(x, y) - 0.36 + (abs(y) - 1.9) * 0.045, lambda x, y: WING_Z(x, y) - 0.08, un))
        # leading edge: a dark lip with the cyan running strip under it
        for a, c in ((pl[0], pl[1]), (pl[1], pl[2])):
            A = Vector((a[0], sd * a[1], WING_Z(*a) - 0.06))
            B_ = Vector((c[0], sd * c[1], WING_Z(*c) - 0.06))
            b.line(A, B_, 0.06, dk)
            b.line(A + Vector((0.06, 0, -0.13)), B_ + Vector((0.06, 0, -0.13)), 0.035, cy)
            b.glow.append(bpy.context.object)
        # flaps, a tie-down strip and an access panel
        fl = [(-5.25, 4.5), (-6.85, 3.08), (-6.35, 3.0), (-4.85, 4.35)]
        prism(b, "flap", [(x, sd * y) for x, y in fl], lambda x, y: WING_Z(x, y), lambda x, y: WING_Z(x, y) + 0.03, paint(b, "white_g", WHITE2, wear=0.3))
        bx(b, -3.9, -3.1, sd * 3.2 - 0.18, sd * 3.2 + 0.18, WING_Z(0, 3.2) + 0.0, WING_Z(0, 3.2) + 0.05, dk)
        bx(b, -1.9, -1.4, sd * 3.0 - 0.10, sd * 3.0 + 0.10, WING_Z(0, 3.0) + 0.0, WING_Z(0, 3.0) + 0.05, dk)
        # walkway grip strip beside the hull
        bx(b, -5.8, -0.6, sd * 2.35 - 0.14, sd * 2.35 + 0.14, WING_Z(0, 2.35) - 0.02, WING_Z(0, 2.35) + 0.025, b.m("grip", (0.42, 0.44, 0.46)))
    return out


def pod(b, x, y, z, r, ln, side, tilt):
    """an engine barrel on its hinge: level = flying, straight down = hovering (nozzle at the back / bottom)"""
    piv = C.empty("pod", (x, y, z), b.root)
    wh = paint(b, "podw", WHITE, wear=0.35)
    dk = paint(b, "dark", DARK, wear=0.3, dust=0.4)
    st = paint(b, "steelw", STEEL, wear=0.4)

    def ring(px, rr):
        return (x + px, [(y + math.cos(a) * rr, z + math.sin(a) * rr) for a in [(i + 0.5) / 16 * 2 * math.pi for i in range(16)]])
    h = ln / 2
    loft(b, "barrel", [ring(-h * 0.72, r * 0.80), ring(-h * 0.45, r), ring(h * 0.62, r), ring(h * 0.92, r * 0.86)], wh, piv, smooth=30)
    loft(b, "lip", [ring(h * 0.90, r * 0.88), ring(h, r * 0.78)], dk, piv, smooth=30)
    o = b.cyl((x + h * 1.0, y, z), r * 0.64, 0.04, b.m("nozz", BLACK), segs=16, axis="X")
    C.attach(o, piv)
    o = b.cyl((x + h * 1.02, y, z), r * 0.2, 0.08, st, segs=10, axis="X")
    C.attach(o, piv)
    loft(b, "noz", [ring(-h, r * 0.62), ring(-h * 0.70, r * 0.78)], dk, piv, smooth=30)
    o = b.cyl((x - h - 0.02, y, z), r * 0.48, 0.05, burn(b), segs=14, axis="X", glow=b.hot)
    C.attach(o, piv)
    for px in (-0.42, 0.12, 0.6):
        loft(b, "band", [ring(h * px - 0.045, r * 1.035), ring(h * px + 0.045, r * 1.035)], dk, piv, smooth=30)
    bx(b, x - h * 0.3, x + h * 0.02, y - 0.13, y + 0.13, z + r * 0.93, z + r * 1.10, dk, parent=piv)
    bx(b, x + h * 0.2, x + h * 0.5, y - side * r * 0.6 - 0.02, y + side * r * 0.2, z - r * 1.03, z - r * 0.90, b.m("orange", ORANGE), parent=piv)
    piv.rotation_euler = (0, -math.radians(90.0 * tilt), 0)
    return piv


def pods(b, tilt):
    dk = paint(b, "dark", DARK, wear=0.3, dust=0.4)
    for sd in (1, -1):
        # wing tips
        zt = 2.02
        pod(b, -3.95, sd * 6.32, zt + 0.02, 0.56, 3.3, sd, tilt)
        rbox(b, -4.35, -3.55, min(sd * 5.4, sd * 5.86), max(sd * 5.4, sd * 5.86), zt - 0.2, zt + 0.16, dk, 0.06)
        # cheeks, on a short stub ahead of the wing
        pod(b, 2.55, sd * 2.92, 2.30, 0.40, 2.2, sd, tilt)
        rbox(b, 2.3, 2.8, min(sd * 1.7, sd * 2.6), max(sd * 1.7, sd * 2.6), 2.18, 2.42, dk, 0.05)
        # nav lights: red to port, green to starboard
        bx(b, -3.25, -3.05, sd * 5.45 - 0.06, sd * 5.45 + 0.06, 1.98, 2.12, b.m("navr" if sd > 0 else "navg", RED if sd > 0 else GREEN), glow=True)


def gear(b):
    dk = paint(b, "dark", DARK, wear=0.3, dust=0.4)
    st = paint(b, "steelw", STEEL, wear=0.4)
    un = paint(b, "white_g", WHITE2, wear=0.3)
    for x, y in ((4.5, 0.0), (-3.7, 1.75), (-3.7, -1.75)):
        zt = 1.35 if x > 0 else 1.2
        rbox(b, x - 0.22, x + 0.22, y - 0.2, y + 0.2, 0.62, zt, dk, 0.04)
        b.line((x, y, 0.9), (x + 0.12, y, 0.14), 0.09, st)
        b.line((x - 0.45, y, 1.1), (x + 0.05, y, 0.35), 0.045, st)
        rbox(b, x - 0.32, x + 0.52, y - 0.32, y + 0.32, 0.0, 0.14, dk, 0.05)
        for s in (-1, 1):
            bx(b, x - 0.6, x + 0.5, y + s * 0.42 - 0.025, y + s * 0.42 + 0.025, 0.72, zt - 0.05, un)


def ramp(b, up):
    """up 0 = down on the ground .. 1 = shut. The lower leaf folds in behind the upper one as she shuts."""
    hx, hz = -7.0, DECK - 0.04
    L1, L2, w = 2.30, 1.22, 1.55
    a0 = -math.asin(min((hz - 0.03) / (L1 + L2), 1.0))
    a = a0 + (math.radians(92) - a0) * up
    fold = math.radians(172) * max(0.0, (up - 0.25) / 0.75)
    pl = paint(b, "rampp", (0.36, 0.385, 0.41), wear=0.35, dust=0.3)
    skin = paint(b, "hull", WHITE)
    rib = b.m("rib", (0.22, 0.24, 0.27))
    cy = b.m("cyl", CYAN)
    hz_ = b.m("hazard", (0.80, 0.62, 0.18))

    def leaf(px, pz, ang, ln, tip):
        r = Matrix.Translation((px, 0, pz)) @ Matrix.Rotation(ang, 4, "Y")
        # local -x runs down the leaf; +z its walking side
        def P(x0, x1, y0, y1, z0, z1, m, glow=False):
            V = [(x, y, z) for x in (x0, x1) for y in (y0, y1) for z in (z0, z1)]
            F = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
            mesh(b, "leaf", [r @ Vector(v) for v in V], F, m, glow=glow)
        P(-ln, 0, -w, w, -0.05, 0.0, pl)
        P(-ln, 0, -w - 0.02, w + 0.02, -0.12, -0.05, skin)
        n = int(ln / 0.32)
        for i in range(1, n + 1):
            P(-i * ln / (n + 0.5), -i * ln / (n + 0.5) + 0.07, -w + 0.2, w - 0.2, 0.0, 0.03, rib)
        for s in (-1, 1):
            P(-ln, 0, s * (w - 0.06) - 0.05, s * (w - 0.06) + 0.05, 0.0, 0.06, hz_)
        if tip:
            P(-ln, -ln + 0.08, -w + 0.15, w - 0.15, 0.0, 0.035, cy, glow=True)
        e = r @ Vector((-ln, 0, 0))
        return e
    # Matrix.Rotation about +Y by ang turns local -x up for ang > 0
    e = leaf(hx, hz, a, L1, False)
    leaf(e.x, e.z, a + fold, L2, True)
    # the side struts while it is not shut
    if up < 0.9:
        for s in (-1, 1):
            q = Matrix.Translation((hx, 0, hz)) @ Matrix.Rotation(a, 4, "Y") @ Vector((-1.5, s * (w + 0.02), 0.03))
            b.line((hx + 0.1, s * (w + 0.05), 2.75), q, 0.04, b.m("steel", STEEL))


def stern_frame(b):
    dk = paint(b, "dark", DARK, wear=0.3, dust=0.4)
    for s in (-1, 1):
        rbox(b, -7.12, -6.85, s * 1.75 - 0.14, s * 1.75 + 0.14, 1.25, 3.55, dk, 0.04)
        bx(b, -7.16, -7.11, s * 1.75 - 0.05, s * 1.75 + 0.05, 2.0, 3.2, b.m("cyl", CYAN), glow=True)
    rbox(b, -7.15, -6.85, -1.85, 1.85, 3.36, 3.62, dk, 0.04)
    bx(b, -7.2, -7.12, -0.7, 0.7, 3.40, 3.50, b.m("lampw", (1.0, 0.93, 0.80)), glow=True)


def markings(b):
    """registration A3-112, service panels and wear on the side he sees"""
    dk = b.m("mark", (0.30, 0.33, 0.37))
    or_ = b.m("orange", ORANGE)
    g = {"A": ["010", "101", "111", "101", "101"], "3": ["110", "001", "010", "001", "110"], "-": ["000", "000", "111", "000", "000"],
         "1": ["010", "110", "010", "010", "111"], "2": ["110", "001", "010", "100", "111"]}
    # on the flat upper flank (between z 2.4 and 3.5 the wall leans in)
    def wall_y(z):
        return 2.14 + (1.86 - 2.14) * (z - 2.4) / 1.1
    px = 0.115
    x = -5.9
    for ch in "A3-112":
        for r, row in enumerate(g[ch]):
            for c, v in enumerate(row):
                if v == "1":
                    z = 3.30 - r * px
                    y = wall_y(z)
                    for s in (-1, 1):
                        xx = x + c * px if s < 0 else -x - 5.9 - 2.6 - c * px - 0.0
                        if s < 0:
                            bx(b, xx, xx + px, -y - 0.012, -y + 0.05, z, z + px, dk)
        x += px * 4
    for s in (-1, 1):
        y = wall_y(3.0)
        bx(b, -2.6, -1.9, s * (y + 0.0) - 0.03, s * (y + 0.0) + 0.03, 2.86, 3.14, b.m("portl", (0.13, 0.17, 0.21)))
        bx(b, -0.6, 0.1, s * y - 0.03, s * y + 0.03, 2.86, 3.14, b.m("portg", (0.90, 0.82, 0.62)), glow=True)
        # orange rescue tab by the canopy, a pale replaced plate, a scuffed service hatch
        bx(b, 1.05, 1.35, s * wall_y(2.75) - 0.03, s * wall_y(2.75) + 0.03, 2.68, 2.84, or_)
        # RCS block near the nose
        rbox(b, 5.55, 5.95, s * 1.02 - 0.12, s * 1.02 + 0.12, 2.42, 2.66, paint(b, "dark", DARK), 0.04)


# ------------------------------------------------------------------ her inside (hold, cabin, cockpit)
def bulkhead(b, x, prof_air, cut):
    """a wall across her with a 1.2 x 2.25 m door. Cut view: only the far part stays tall."""
    wl = paint(b, "wall", WALL, wear=0.12)
    dk = b.m("trim", DARK)
    cy = b.m("cyl", CYAN)
    P = sym(prof_air)
    P = [(y, max(z, DECK)) for y, z in P]
    ob = loft(b, "bulk", [(x - 0.07, P), (x + 0.07, P)], wl)
    cs = [T._cutter(x - 1, -0.6, 0.0, x + 1, 0.6, DECK + 2.2)]
    if cut:
        cs.append(T._cutter(x - 1, -9.0, DECK + 0.42, x + 1, 0.61, 9.0))
    for o in boolean([ob], cs):
        bpy.data.objects.remove(o, do_unlink=True)
    top = DECK + 2.2
    bx(b, x - 0.11, x + 0.11, 0.6, 0.72, DECK, top + 0.08, dk)
    bx(b, x - 0.11, x + 0.11, -0.72, -0.6, DECK, DECK + 0.46 if cut else top + 0.08, dk)
    if not cut:
        bx(b, x - 0.11, x + 0.11, -0.72, 0.72, top, top + 0.1, dk)
    bx(b, x - 0.14, x - 0.10, 0.63, 0.69, DECK + 0.9, DECK + 1.9, cy, glow=True)


def machines(b, yw):
    """her systems you can put a hand on (Grigor 12-29 "add functions to the ship"): each one looks like what it is and
    sits where ShipKind.systems has its mark. Ramp jack, cooler, pod drives, batteries, fuel hatch in the hold."""
    zf = DECK
    dk, dk2, st = b.m("trim", DARK), b.m("trim2", DARK2), b.m("steel", STEEL)
    yl = paint(b, "yellowm", (0.84, 0.66, 0.22), wear=0.35)
    gr = paint(b, "greenm", (0.34, 0.50, 0.42), wear=0.35)
    cop = b.m("copper", (0.72, 0.42, 0.24))
    # ramp jack: a yellow gearbox by the hinge with its screw and motor
    rbox(b, -6.93, -6.56, 1.30, 1.78, zf, zf + 0.62, yl, 0.05)
    b.cyl((-6.74, 1.52, zf + 0.76), 0.13, 0.30, dk, segs=12)
    b.line((-6.74, 1.56, zf + 0.9), (-6.74, 1.66, zf + 1.75), 0.05, st)
    for i in range(5):
        b.cyl((-6.74, 1.575 + i * 0.018, zf + 1.02 + i * 0.15), 0.065, 0.04, dk2, segs=8)
    b.blocks.append([-6.95, 1.28, -6.5, 1.9])
    # cooler: a finned box on the wall over the first two seats, its fan, two copper pipes along the wall
    rbox(b, -5.95, -4.95, 1.36, 1.80, 2.88, 3.37, paint(b, "coolm", (0.60, 0.68, 0.72), wear=0.3), 0.04)
    for i in range(4):
        bx(b, -5.32, -4.99, 1.33, 1.37, 2.94 + i * 0.105, 2.99 + i * 0.105, dk)
    b.cyl((-5.64, 1.345, 3.125), 0.21, 0.05, dk, segs=18, axis="Y")
    b.cyl((-5.64, 1.315, 3.125), 0.06, 0.03, st, segs=10, axis="Y")
    for k in range(4):
        a = k * math.pi / 2 + 0.5
        b.line((-5.64, 1.31, 3.125), (-5.64 + 0.17 * math.cos(a), 1.31, 3.125 + 0.17 * math.sin(a)), 0.035, st)
    for z in (3.02, 3.14):
        b.line((-4.96, yw(z) - 0.07, z), (-4.0, yw(z) - 0.07, z), 0.03, cop)
    # pod drives: the green gearbox at the wing root with its yellow wheel and a hand crank
    rbox(b, -4.02, -3.18, 1.36, 1.80, 2.84, 3.37, gr, 0.06)
    b.cyl((-3.62, 1.33, 3.10), 0.21, 0.07, yl, segs=16, axis="Y")
    b.cyl((-3.62, 1.28, 3.10), 0.08, 0.05, dk, segs=10, axis="Y")
    b.line((-3.62, 1.25, 3.10), (-3.45, 1.25, 3.22), 0.035, st)
    b.line((-3.45, 1.26, 3.22), (-3.45, 1.16, 3.22), 0.035, dk)
    # batteries: two cells in a rack beside the crates, fat leads to the power plant
    rbox(b, -4.25, -3.34, -1.74, -1.10, zf, zf + 0.16, dk, 0.03)
    for x in (-4.03, -3.56):
        rbox(b, x - 0.19, x + 0.19, -1.68, -1.16, zf + 0.16, zf + 0.62, b.m("battc", (0.20, 0.36, 0.40)), 0.04)
        bx(b, x - 0.195, x + 0.195, -1.55, -1.42, zf + 0.30, zf + 0.625, yl)
        bx(b, x - 0.12, x + 0.12, -1.30, -1.22, zf + 0.62, zf + 0.64, b.m("cyl", CYAN), glow=True)
    b.line((-4.03, -1.6, zf + 0.66), (-3.56, -1.6, zf + 0.66), 0.03, b.m("lead", (0.62, 0.16, 0.12)))
    b.line((-3.4, -1.5, zf + 0.5), (-2.95, -1.45, zf + 0.45), 0.035, b.m("lead", (0.62, 0.16, 0.12)))
    # fuel tank: under the floor, its round hatch with a filler neck and a gauge
    b.cyl((-4.75, 0.25, zf + 0.012), 0.36, 0.024, dk2, segs=24)
    b.cyl((-4.75, 0.25, zf + 0.022), 0.29, 0.024, yl, segs=24)
    b.cyl((-4.75, 0.25, zf + 0.030), 0.20, 0.026, dk, segs=20)
    b.cyl((-4.75, 0.25, zf + 0.036), 0.09, 0.030, st, segs=12)


def interior(b, cut):
    fl = paint(b, "floor", FLOOR, wear=0.25)
    fl2 = b.m("floor2", tuple(c * 0.80 for c in FLOOR))
    fl3 = paint(b, "floor3", tuple(min(1, c * 1.22) for c in FLOOR), wear=0.2)
    wl = paint(b, "wall", WALL, wear=0.12)
    wl2 = paint(b, "wall2", WALL2, wear=0.15)
    dk = b.m("trim", DARK)
    dk2 = b.m("trim2", DARK2)
    cy = b.m("cyl", CYAN)
    st = b.m("steel", STEEL)
    seat = paint(b, "seat", SEAT, wear=0.12)
    seat2 = b.m("seat2", tuple(c * 1.35 for c in SEAT))
    scr = b.m("screen", (0.30, 0.78, 0.90))
    scr2 = b.m("screen2", AMBER)
    zf = DECK
    B = b.blocks

    # floors: hold, cabin, cockpit
    prism(b, "fl", [(-7.0, -1.78), (1.75, -1.78), (1.75, 1.78), (-7.0, 1.78)], zf - 0.12, zf, fl)
    prism(b, "fl_c", [(1.75, -1.62), (3.2, -1.36), (4.9, -0.95), (5.5, -0.7), (5.5, 0.7), (4.9, 0.95), (3.2, 1.36), (1.75, 1.62)], zf - 0.12, zf, fl)
    # ---- hold: lashing grid 5 x 3, hazard line at the ramp, wall ribs and light strips
    for i in range(6):
        x = -6.7 + i * 0.98
        bx(b, x - 0.025, x + 0.025, -1.6, 1.6, zf, zf + 0.012, fl2)
    for y in (-0.62, 0.62):
        bx(b, -6.7, -1.8, y - 0.025, y + 0.025, zf, zf + 0.012, fl2)
    for i in range(6):
        for y in (-0.62, 0.62):
            bx(b, -6.7 + i * 0.98 - 0.07, -6.7 + i * 0.98 + 0.07, y - 0.07, y + 0.07, zf, zf + 0.02, st)
    for k in range(11):
        bx(b, -6.95, -6.78, -1.6 + k * 0.30, -1.6 + k * 0.30 + 0.15, zf, zf + 0.014, b.m("hazard", (0.80, 0.62, 0.18)))
    yw = lambda z: 1.90 - max(0.0, z - 2.40) * 0.25          # noqa: E731  far wall's face at height z
    for x in (-6.6, -5.15, -3.7, -2.25):
        for z0, z1 in ((zf, 2.4), (2.4, 3.36)):
            b.line((x, yw(z0) - 0.02, z0), (x, yw(z1) - 0.02, z1), 0.06, wl2)
    b.line((-6.8, yw(3.3) - 0.05, 3.32), (-1.75, yw(3.3) - 0.05, 3.32), 0.045, cy)
    b.glow.append(bpy.context.object)
    # wall padding between the ribs, a red pull handle, stencilled plates
    for i, x in enumerate((-5.88, -4.43, -2.98)):
        bx(b, x - 0.55, x + 0.55, 1.78, 1.90, 2.12, 2.92, wl2 if i % 2 else paint(b, "pad", (0.42, 0.49, 0.56), wear=0.15))
    # four fold-down jump seats along the far wall (the squad rides here)
    for i in range(4):
        x = -6.2 + i * 0.95
        rbox(b, x - 0.27, x + 0.27, 1.30, 1.78, zf + 0.42, zf + 0.52, seat, 0.03)
        rbox(b, x - 0.27, x + 0.27, 1.70, 1.84, zf + 0.52, zf + 1.22, seat, 0.03)
        bx(b, x - 0.17, x + 0.17, 1.66, 1.71, zf + 1.24, zf + 1.42, seat2)
        for s in (-0.12, 0.12):
            bx(b, x + s - 0.025, x + s + 0.025, 1.66, 1.71, zf + 0.55, zf + 1.22, b.m("belt", ORANGE))
        b.line((x, 1.45, zf + 0.42), (x, 1.78, zf + 0.05), 0.025, st)
    B.append([-6.5, 1.32, -3.05, 1.9])
    # gear locker + suit rack against the bulkhead
    rbox(b, -2.75, -1.72, 1.12, 1.80, zf, zf + 1.95, dk2, 0.05)
    bx(b, -2.26, -2.22, 1.10, 1.13, zf + 0.1, zf + 1.85, dk)
    for x in (-2.50, -1.98):
        bx(b, x - 0.14, x + 0.14, 1.09, 1.12, zf + 1.35, zf + 1.6, wl2)
        bx(b, x + 0.02, x + 0.07, 1.07, 1.12, zf + 0.85, zf + 1.05, cy, glow=True)
    B.append([-2.75, 1.12, -1.72, 1.9])
    # near side: strapped cargo (low, so nothing hides him), the power cell and its lead
    for x0, w, d, h, col in ((-6.35, 0.95, 0.86, 0.72, (0.46, 0.50, 0.54)), (-5.32, 0.95, 0.86, 0.72, (0.60, 0.50, 0.34))):
        m = paint(b, "crate%s" % str(col), col, wear=0.3)
        rbox(b, x0, x0 + w, -1.74, -1.74 + d, zf, zf + h, m, 0.05)
        bx(b, x0 + w * 0.42, x0 + w * 0.58, -1.76, -1.73 + d, zf + 0.02, zf + h + 0.02, dk)
        bx(b, x0 - 0.01, x0 + 0.02, -1.74 + d * 0.3, -1.74 + d * 0.7, zf + h * 0.45, zf + h * 0.62, wl)
    bx(b, -5.95, -5.6, -1.5, -1.2, zf + 0.72, zf + 0.92, b.m("orange", ORANGE))
    B += [[-6.35, -1.9, -4.37, -0.86], [-4.28, -1.9, -3.30, -1.02]]
    machines(b, yw)
    rbox(b, -2.95, -1.72, -1.76, -1.12, zf, zf + 0.80, wl2, 0.05)
    b.cyl((-2.55, -1.42, zf + 0.86), 0.20, 0.14, dk, segs=14)
    bx(b, -2.12, -1.86, -1.55, -1.25, zf + 0.80, zf + 0.84, scr, glow=True)
    b.line((-2.95, -1.4, zf + 0.12), (-3.4, -1.2, zf + 0.05), 0.04, b.m("hose", (0.12, 0.12, 0.13)))
    B.append([-2.95, -1.9, -1.72, -1.12])
    bulkhead(b, -1.62, AIR[0][1], cut)
    # ---- cabin: his bunk along the far wall, galley on the near side, a mat, small things of his own
    prism(b, "mat", [(-1.2, -0.52), (1.35, -0.52), (1.35, 0.62), (-1.2, 0.62)], zf, zf + 0.015, fl3)
    rbox(b, -1.42, 0.92, 0.98, 1.84, zf, zf + 0.44, wl2, 0.04)
    for x in (-0.85, 0.35):
        bx(b, x - 0.45, x + 0.45, 0.955, 0.985, zf + 0.10, zf + 0.36, wl)
        bx(b, x - 0.10, x + 0.10, 0.94, 0.96, zf + 0.21, zf + 0.25, dk)
    rbox(b, -1.38, 0.88, 1.02, 1.80, zf + 0.44, zf + 0.60, b.m("sheet", (0.80, 0.80, 0.76)), 0.05)
    rbox(b, -0.72, 0.89, 1.00, 1.81, zf + 0.50, zf + 0.655, paint(b, "blanket", BLUE, wear=0.2), 0.05)
    bx(b, -0.70, -0.55, 1.0, 1.81, zf + 0.655, zf + 0.67, b.m("sheet", (0.80, 0.80, 0.76)))
    rbox(b, -1.32, -0.95, 1.12, 1.72, zf + 0.60, zf + 0.74, b.m("pillow", (0.90, 0.90, 0.87)), 0.06)
    B.append([-1.5, 0.98, 0.92, 1.9])
    bx(b, -1.35, 0.8, 1.56, 1.80, zf + 1.42, zf + 1.47, dk2)
    rng = random.Random(4)
    x = -1.28
    for col in ((0.62, 0.22, 0.18), (0.24, 0.36, 0.44), (0.72, 0.60, 0.36), (0.30, 0.42, 0.32), (0.55, 0.52, 0.48)):
        w = rng.uniform(0.06, 0.10)
        bx(b, x, x + w, 1.60, 1.76, zf + 1.47, zf + 1.47 + rng.uniform(0.2, 0.27), b.m("bk%s" % str(col), col))
        x += w + 0.015
    b.cyl((-0.35, 1.68, zf + 1.53), 0.05, 0.12, b.m("mug", (0.85, 0.84, 0.80)), segs=8)
    b.cyl((0.05, 1.68, zf + 1.53), 0.07, 0.12, b.m("pot", (0.55, 0.33, 0.22)), segs=8)
    for i in range(5):
        a = i * 1.26
        b.line((0.05, 1.68, zf + 1.58), (0.05 + 0.14 * math.cos(a), 1.68 + 0.08 * math.sin(a), zf + 1.80), 0.03, b.m("leaf", (0.32, 0.52, 0.28)))
    bx(b, 0.35, 0.70, 1.77, 1.80, zf + 1.52, zf + 1.78, b.m("photo", (0.70, 0.50, 0.34)))
    b.line((-1.4, yw(3.3) - 0.05, 3.32), (1.55, yw(3.3) - 0.05, 3.32), 0.045, b.m("warm", (1.0, 0.86, 0.62)))
    b.glow.append(bpy.context.object)
    # life support in the corner past the bunk: two filter drums behind a grille, an air duct up, its lamp
    rbox(b, 1.00, 1.60, 1.12, 1.80, zf, zf + 1.85, paint(b, "lifes", (0.52, 0.60, 0.58), wear=0.3), 0.04)
    bx(b, 1.06, 1.54, 1.09, 1.12, zf + 0.95, zf + 1.65, dk)
    for i in range(6):
        bx(b, 1.09, 1.51, 1.07, 1.10, zf + 1.00 + i * 0.11, zf + 1.05 + i * 0.11, st)
    for x in (1.18, 1.43):
        b.cyl((x, 1.06, zf + 0.42), 0.12, 0.56, b.m("drum", (0.88, 0.87, 0.82)), segs=12)
        b.cyl((x, 1.06, zf + 0.72), 0.125, 0.05, b.m("drumcap", (0.22, 0.52, 0.62)), segs=12)
    b.line((1.3, 1.5, zf + 1.8), (1.3, 1.5, zf + 2.1), 0.10, wl2)
    B.append([1.0, 1.1, 1.6, 1.9])
    # galley: counter with a dispenser, hob, sink, a bottle; a fold-out stool
    rbox(b, -1.42, 0.55, -1.78, -1.18, zf, zf + 0.86, wl, 0.04)
    bx(b, -1.44, 0.57, -1.80, -1.15, zf + 0.86, zf + 0.92, dk2)
    bx(b, -1.25, -0.80, -1.68, -1.30, zf + 0.92, zf + 0.935, st)
    b.cyl((-0.42, -1.48, zf + 0.935), 0.15, 0.02, dk, segs=14)
    b.cyl((-0.42, -1.48, zf + 0.945), 0.08, 0.02, b.m("hob", (0.98, 0.42, 0.16)), segs=12, glow=True)
    rbox(b, -0.02, 0.40, -1.74, -1.36, zf + 0.92, zf + 1.22, dk, 0.03)
    bx(b, 0.04, 0.34, -1.37, -1.345, zf + 1.04, zf + 1.17, scr2, glow=True)
    b.cyl((-0.65, -1.30, zf + 0.99), 0.04, 0.14, b.m("mug", (0.85, 0.84, 0.80)), segs=8)
    B.append([-1.5, -1.9, 0.57, -1.15])
    b.cyl((1.05, -1.25, zf + 0.44), 0.19, 0.07, seat, segs=14)
    b.cyl((1.05, -1.25, zf + 0.21), 0.04, 0.42, st, segs=6)
    B.append([0.85, -1.45, 1.25, -1.05])
    bulkhead(b, 1.70, [(1.35, zf), (1.70, 1.85), (1.84, 2.40), (1.42, 3.36), (1.36, 3.62)], cut)
    # ---- cockpit: two seats behind each other, wrap-round console, side shelf on the far side
    for x, dz in ((3.95, 0.0), (2.55, 0.14)):
        if dz:
            rbox(b, x - 0.50, x + 0.50, -0.48, 0.48, zf, zf + dz, dk2, 0.03)
        z = zf + dz
        rbox(b, x - 0.12, x + 0.12, -0.14, 0.14, z, z + 0.34, dk, 0.03)
        rbox(b, x - 0.30, x + 0.32, -0.31, 0.31, z + 0.34, z + 0.50, seat, 0.05)
        rbox(b, x - 0.46, x - 0.28, -0.30, 0.30, z + 0.42, z + 1.22, seat, 0.05)
        rbox(b, x - 0.48, x - 0.31, -0.17, 0.17, z + 1.24, z + 1.46, seat2, 0.04)
        for s in (-1, 1):
            bx(b, x - 0.25, x + 0.22, s * 0.36 - 0.05, s * 0.36 + 0.05, z + 0.62, z + 0.68, dk)
        B.append([x - 0.48, -0.42, x + 0.34, 0.42])
    con = [(4.75, -0.92), (5.35, -0.66), (5.35, 0.66), (4.75, 0.92), (4.62, 0.70), (4.95, 0.40), (4.95, -0.40), (4.62, -0.70)]
    prism(b, "cons", con, zf, zf + 0.80, dk)
    for y, w in ((-0.62, 0.22), (0.0, 0.62), (0.62, 0.22)):
        o = bx(b, 4.94 if abs(y) < 0.1 else 4.86, 5.02 if abs(y) < 0.1 else 4.94, y - w / 2, y + w / 2, zf + 0.78, zf + 1.04, scr if abs(y) < 0.1 else scr2, glow=True)
        o.rotation_euler = (0, 0.35, 0)
    bx(b, 4.99, 5.09, -0.38, 0.38, zf + 0.72, zf + 0.80, dk2)
    b.line((4.55, 0.0, zf), (4.42, 0.0, zf + 0.72), 0.04, dk)
    b.line((4.42, -0.14, zf + 0.72), (4.42, 0.14, zf + 0.72), 0.04, dk2)
    B.append([4.5, -1.2, 5.6, 1.2])
    for s in ((1,) if cut else (1, -1)):
        prism(b, "side", [(2.0, s * 1.62), (4.55, s * 1.12), (4.55, s * 0.80), (2.0, s * 1.22)], zf + 0.45, zf + 0.72, dk2)
        for i in range(4):
            x = 2.35 + i * 0.52
            y = s * (1.42 - (x - 2.0) * 0.18)
            bx(b, x - 0.14, x + 0.14, y - 0.09, y + 0.09, zf + 0.72, zf + 0.745, (scr, cy, scr2, scr)[i], glow=True)
    B.append([1.9, 0.98, 4.6, 1.9])
    b.lamps += [[-5.4, 0.2, 3.3, 0.85, 0.80, 0.92, 1.0], [-3.0, 0.2, 3.3, 0.75, 0.80, 0.92, 1.0], [-0.2, 0.3, 3.2, 0.95, 1.0, 0.80, 0.56],
                [4.2, 0.0, 2.6, 0.75, 0.55, 0.88, 1.0]]


# ------------------------------------------------------------------ put together
def make(state):
    """state: ramp 0..1, tilt 0..1, gear bool, cut bool"""
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob, do_unlink=True)
    C.MATS.clear()
    for m in list(bpy.data.materials):
        bpy.data.materials.remove(m)
    C.HGT[0] = state.get("range", RANGE)
    b = T.B()
    b.hot = state.get("hot", False)
    cut = state.get("cut", False)
    hull(b)
    wings(b)
    pods(b, state["tilt"])
    stern_frame(b)
    markings(b)
    if state["gear"]:
        gear(b)
    if cut:
        # the camera side goes above knee height, the roof and everything on it goes; the far wall and wing stay
        obs = [o for o in b.root.children_recursive if o.type == "MESH" and not (o.parent and o.parent.name.startswith("pod"))]
        cs = [T._cutter(-60, -2.75, DECK + 0.42, 6.05, 1.60, 60.0), T._cutter(-60, -60, DECK + 2.02, 6.05, 60, 60.0),
              T._cutter(-60, -1.80, DECK + 0.02, -6.7, 1.60, 60.0)]
        for o in boolean(obs, cs):
            if o in b.glow:
                b.glow.remove(o)
            bpy.data.objects.remove(o, do_unlink=True)
    else:
        canopy(b)
        spine(b)
        engine(b)
    interior(b, cut)
    if cut and state["ramp"] > 0.9:
        # shut, seen from inside: only her inner sill, cut low like the near wall
        bx(b, -7.12, -7.0, -1.6, 1.6, DECK - 0.1, DECK + 0.42, paint(b, "rampp", (0.36, 0.385, 0.41), wear=0.35))
        bx(b, -7.14, -6.98, -1.6, 1.6, DECK + 0.42, DECK + 0.47, b.m("hazard", (0.80, 0.62, 0.18)))
    else:
        ramp(b, state["ramp"])
    bpy.context.view_layer.update()
    return b


_cams = {}


def camera(px_w, px_h, mpp, lift, ss=SS):
    cam_d = bpy.data.cameras.new("cam")
    cam_d.type = "ORTHO"
    cam = bpy.data.objects.new("cam", cam_d)
    bpy.context.scene.collection.objects.link(cam)
    cam.rotation_euler = (math.radians(90.0 - PITCH), 0, math.radians(-45.0))
    bpy.context.view_layer.update()
    rot = cam.matrix_world.to_3x3()
    up = rot @ Vector((0, 1, 0))
    view = rot @ Vector((0, 0, -1))
    cam.location = up * (lift * mpp) - view * 80.0         # the origin sits lift px under the middle
    cam_d.ortho_scale = max(px_w, px_h) * mpp
    cam_d.clip_end = 200
    sc = bpy.context.scene
    sc.camera = cam
    sc.render.resolution_x = px_w * ss
    sc.render.resolution_y = px_h * ss


def shoot(b, sc, tmp, w, h, mpp, lift, ground):
    """-> cropped (col rgba, nh rgba, anchor px)"""
    a, col, nv, hh = C.render_frame(sc, tmp)
    saved = T.swap_pass(b, True)
    C.set_mode(0)
    sc.render.filepath = tmp
    bpy.ops.render.render(write_still=True)
    g = C.read_exr(tmp)
    T.restore(saved)
    glow = g[..., 0] / np.maximum(a, 1e-6)
    aor = T.ao_pass(b, sc, tmp, ground=ground)
    ao = aor[..., 0] / np.maximum(a, 1e-6)
    lit = np.clip(glow, 0, 1)[..., None]
    col = col * (0.42 + 0.58 * np.clip(ao, 0, 1))[..., None] * (1 - lit) + col * lit
    ac = a.reshape(h, SS, w, SS).mean(axis=(1, 3))
    cc = C.lin_to_srgb(C.box(col, a))
    nn = C.box(nv, a)
    hb = C.box(hh, a)
    gl = np.clip(C.box(glow, a), 0, 1)
    on = ac >= 0.45
    ys, xs = np.nonzero(on)
    y0, y1, x0, x1 = int(ys.min()), int(ys.max()) + 1, int(xs.min()), int(xs.max()) + 1
    if y0 == 0 or x0 == 0 or y1 == h or x1 == w:
        print("!! touches the edge", y0, y1, x0, x1, w, h)
    rgba = np.zeros((h, w, 4), np.uint8)
    rgba[..., :3] = (np.clip(cc, 0, 1) * 255 + 0.5).astype(np.uint8)
    rgba[..., 3] = np.where(on, 255, 0)
    nl = nn[..., :2] / np.maximum(np.linalg.norm(nn, axis=2, keepdims=True)[..., :1], 1e-6)
    nh = np.zeros((h, w, 4), np.uint8)
    nh[..., 0] = np.clip((nl[..., 0] * 0.5 + 0.5) * 255 + 0.5, 0, 255)
    nh[..., 1] = np.clip((nl[..., 1] * 0.5 + 0.5) * 255 + 0.5, 0, 255)
    nh[..., 2] = np.clip(hb * 255 + 0.5, 0, 255)
    nh[..., 3] = np.clip(255 - gl * 255 + 0.5, 0, 255)
    return rgba[y0:y1, x0:x1], nh[y0:y1, x0:x1], [round(w / 2.0 - x0, 1), round(h / 2.0 + lift - y0, 1)]


def top_card(b, sc, tmp):
    n = int(math.ceil(22.0 / T.TOP_MPP / 4.0)) * 4
    T.top_camera(n)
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
    return n, ta, th


def bottom_card(b, sc, tmp, n):
    cam_d = bpy.data.cameras.new("bot")
    cam_d.type = "ORTHO"
    cam = bpy.data.objects.new("bot", cam_d)
    sc.collection.objects.link(cam)
    cam.location = (0, 0, -60)
    cam.rotation_euler = (math.pi, 0, 0)
    cam_d.ortho_scale = n * T.TOP_MPP
    cam_d.clip_end = 200
    sc.camera = cam
    bpy.ops.render.render(write_still=True)
    t = C.read_exr(tmp)
    ta = t[..., 3]
    th = np.where(ta > 0.3, t[..., 0] / np.maximum(ta, 1e-6), 9.0)
    th = th.reshape(n, 2, n, 2).min(axis=(1, 3))
    return th[::-1]            # seen from below north and south swap


def pack(cells, W):
    cells = sorted(cells, key=lambda c: -c["col"].shape[0])
    x = y = rowh = 0
    for c in cells:
        h, w = c["col"].shape[:2]
        if x + w + 2 > W:
            x, y, rowh = 0, y + rowh + 2, 0
        c["rect"] = [x, y, w, h]
        x += w + 2
        rowh = max(rowh, h)
    H = int(math.ceil((y + rowh) / 8.0) * 8)
    ci = np.zeros((H, W, 4), np.uint8)
    ni = np.zeros((H, W, 4), np.uint8)
    ni[..., 3] = 255
    for c in cells:
        px, py, w, h = c["rect"]
        ci[py:py + h, px:px + w] = c["col"]
        ni[py:py + h, px:px + w] = c["nh"]
    ci, ni = T._atlas_bleed()(ci, ni)
    return ci, ni, W, H


def tone(ci):
    """her white hull a step down: full white burnt out to cream in the valley's sun and lost its panel lines"""
    a = ci.astype(np.float32)
    lum = a[..., :3].max(axis=2) / 255.0
    k = 1.0 - 0.17 * np.clip((lum - 0.42) / 0.25, 0.0, 1.0)
    a[..., :3] *= k[..., None]
    return np.clip(a + 0.5, 0, 255).astype(np.uint8)


def thick(hb):
    """the shadow card: thin wings stand at least 0.8 m deep in it, or a low sun slips through them in specks"""
    hb = hb.copy()
    top = hb[..., 0].astype(np.float32)
    want = hb[..., 1] + 0.8 / RANGE * 255.0
    hb[..., 0] = np.where((hb[..., 3] > 127) & (hb[..., 1] > 12), np.clip(np.maximum(top, want), 0, 255), top).astype(np.uint8)
    return hb


def save(out, stem, ci, ni):
    ci = tone(ci)
    Image.fromarray(ci).save(os.path.join(out, stem + "_col.png"), optimize=True)
    Image.fromarray(ni).save(os.path.join(out, stem + "_nh.png"), optimize=True)


PARKED = [("mule_landed", 0.0, 0.0), ("mule_ramp1", 0.34, 0.0), ("mule_ramp2", 0.70, 0.0), ("mule_shut", 1.0, 0.0),
          ("mule_pods1", 1.0, 0.5), ("mule_pods2", 1.0, 1.0)]


def entry(c, atlas, kind, mech):
    d = {"kind": kind, "biomes": ["any"], "tech": "industrial", "wear": "worn", "mechanics": mech, "sway": 0.0, "height_m": RANGE,
         "real_height_m": 6.5, "footprint_r": 0.0, "tint_slots": ["faction"], "states": {}, "m_per_px": 0.06, "glow": True,
         "anchor": c["anchor"], "rect": c["rect"], "atlas": atlas, "source": "blender 5.3.1: blender/pixel_ships/mule.py"}
    return d


def do_parked(sc, tmp, out, only=None):
    cells = []
    top = None
    for name, r, t in PARKED:
        if only and name != only:
            continue
        b = make({"ramp": r, "tilt": t, "gear": True, "hot": t > 0})
        camera(460, 380, 0.06, 20)
        col, nh, anc = shoot(b, sc, tmp, 460, 380, 0.06, 20, True)
        cells.append({"name": name, "col": col, "nh": nh, "anchor": anc})
        Image.fromarray(col).save("/tmp/prev_%s.png" % name)
        print(name, col.shape, anc, flush=True)
        if name == "mule_landed":
            n, ta, th = top_card(b, sc, tmp)
            bo = bottom_card(b, sc, tmp, n)
            hb = np.zeros((n, n, 4), np.uint8)
            hb[..., 0] = np.clip(th * 255 + 0.5, 0, 255)
            hb[..., 1] = np.clip(bo * 255 + 0.5, 0, 255)
            hb[..., 3] = np.where(ta > 0.4, 255, 0)
            hb[hb[..., 3] == 0] = 0
            top = (n, hb)
    if only:
        return
    ci, ni, W, H = pack(cells, 1024)
    save(out, "mule_parked", ci, ni)
    Image.fromarray(thick(top[1])).save(os.path.join(out, "mule_landed_hb.png"), optimize=True)
    js = load_js(out)
    js["atlases"]["mule_parked"] = {"col": "res://pixel/ships/mule_parked_col.png", "nh": "res://pixel/ships/mule_parked_nh.png", "size": [W, H]}
    for c in cells:
        d = entry(c, "mule_parked", "ship", ["board", "cover"])
        d["top"] = {"img": "res://pixel/ships/mule_landed_hb.png", "range": RANGE, "size": [top[0] * T.TOP_MPP] * 2}
        js["pieces"][c["name"]] = d
    save_js(out, js)
    print("parked atlas", W, H)


def do_cut(sc, tmp, out):
    cells = []
    for name, up in (("mule_landed_cut", 0.0), ("mule_shut_cut", 1.0)):
        b = make({"ramp": up, "tilt": 0.0, "gear": True, "cut": True})
        camera(460, 380, 0.06, 20)
        col, nh, anc = shoot(b, sc, tmp, 460, 380, 0.06, 20, True)
        Image.fromarray(col).save("/tmp/prev_%s.png" % name)
        cells.append({"name": name, "col": col, "nh": nh, "anchor": anc})
    W = cells[0]["col"].shape[1] + 2
    ci, ni, W, H = pack(cells, W + (-W) % 8)
    save(out, "mule_cut", ci, ni)
    js = load_js(out)
    js["atlases"]["mule_cut"] = {"col": "res://pixel/ships/mule_cut_col.png", "nh": "res://pixel/ships/mule_cut_nh.png", "size": [W, H]}
    for c in cells:
        d = entry(c, "mule_cut", "interior", ["interior"])
        d["cut_of"] = "mule_landed"
        js["pieces"][c["name"]] = d
    js["inside"] = {"floor": DECK, "blocks": b.blocks, "lamps": b.lamps, "cut": "mule_landed_cut"}
    save_js(out, js)
    print("cut", W, H)


def load_js(out):
    p = os.path.join(out, "mule_pieces.json")
    if os.path.exists(p):
        return json.load(open(p))
    return {"version": 1, "atlases": {}, "pieces": {}}


def save_js(out, js):
    with open(os.path.join(out, "mule_pieces.json"), "w") as fh:
        json.dump(js, fh, indent=1)


# name, ramp shut, pods, gear down ; flying pictures
FLY = [("hover", 1.0, True), ("lift", 1.0, False), ("swing", 0.5, False), ("cruise", 0.0, False)]
LEANS = [("hover", 1.0, True, 12.0, 15.0), ("lift", 1.0, False, 12.0, 15.0), ("cruise", 0.0, False, 15.0, 20.0)]
CG = 2.6


def turn(b, h, pitch, roll):
    """as valley_main turns her: heading about up, then nose up about her side axis, then right side down; round her middle"""
    r = Matrix.Rotation(math.radians(h), 4, "Z") @ Matrix.Rotation(math.radians(-pitch), 4, "Y") @ Matrix.Rotation(math.radians(roll), 4, "X")
    b.root.matrix_world = Matrix.Translation((0, 0, CG)) @ r @ Matrix.Translation((0, 0, -CG))
    bpy.context.view_layer.update()


def do_fly(sc, tmp, out, lean):
    mpp = LEAN_MPP if lean else FLY_MPP
    px_w, px_h = (150, 130) if lean else (200, 170)
    jobs = []
    if lean:
        for n, t, g, p, r in LEANS:
            jobs += [(n + "_nd", t, g, -p, 0.0, 9), (n + "_nu", t, g, p, 0.0, 9), (n + "_bank", t, g, 0.0, r, 16)]
    else:
        jobs = [(n, t, g, 0.0, 0.0, 17) for n, t, g in FLY]
    step = 22.5 if lean else 11.25
    cells = []
    made = None
    b = None
    for n, t, g, p, r, cnt in jobs:
        if made != (t, g):
            b = make({"ramp": 1.0, "tilt": t, "gear": g, "range": FLY_RANGE, "hot": True})
            made = (t, g)
        camera(px_w, px_h, mpp, 14)
        for i in range(cnt):
            h = 45.0 + i * step
            turn(b, h, p, r)
            col, nh, anc = shoot(b, sc, tmp, px_w, px_h, mpp, 14, False)
            cells.append({"set": n, "i": i, "h": h, "col": col, "nh": nh, "anchor": anc})
        print(n, flush=True)
    ci, ni, W, H = pack(cells, 1024)
    stem = "mule_lean" if lean else "mule_fly"
    save(out, stem, ci, ni)
    js = {"mpp": mpp, "top_m": FLY_RANGE, "y0_m": 0.0, "pitch": PITCH, "yaw": -45.0, "step": step, "size": [W, H], "sets": {}}
    if lean:
        js["lean"] = {n: [p, r] for n, t, g, p, r, cnt in jobs}
    for c in sorted(cells, key=lambda c: (c["set"], c["i"])):
        js["sets"].setdefault(c["set"], []).append({"h": c["h"], "rect": c["rect"], "anchor": c["anchor"]})
    with open(os.path.join(out, stem + ".json"), "w") as fh:
        json.dump(js, fh, indent=1)
    print(stem, W, H)


def main():
    args = C.script_args()
    out = args[0]
    what = args[1] if len(args) > 1 else "all"
    os.makedirs(out, exist_ok=True)
    C.SS = SS
    T.SS = SS
    sc = C.reset()
    C.use_gpu(sc)
    sc.cycles.transparent_max_bounces = 8
    tmp = "/tmp/mule_frame_%d.exr" % os.getpid()
    if what.startswith("mule_"):
        do_parked(sc, tmp, out, what)
    if what in ("parked", "all"):
        do_parked(sc, tmp, out)
    if what in ("cut", "all"):
        do_cut(sc, tmp, out)
    if what in ("fly", "all"):
        do_fly(sc, tmp, out, False)
    if what in ("lean", "all"):
        do_fly(sc, tmp, out, True)


if __name__ == "__main__":
    main()
