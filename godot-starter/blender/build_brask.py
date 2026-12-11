"""
Brask Heavy M-58 ("the Brask") -- greybox builder for Blender 4.2+ / 5.x.

What it does
  Builds the Brask at real scale (58 m long, 2.2 m doors, 3 m main deck)
  from the same shapes as the approved maker-look sketch, then exports
  brask.glb for the Godot starter.

How to use it in Blender (desktop)
  1. Open Blender, go to the Scripting tab, press Open, pick this file.
  2. Press Run Script (the play button). The ship appears in a "Brask" collection.
  3. The file brask.glb is written next to your .blend file (or to your home
     folder if the .blend is not saved yet). Copy it to godot-starter/game/ships/.

How to run it without opening Blender (command line)
  blender --background --python build_brask.py -- /path/to/brask.glb

Axes
  The sketch uses x = length (nose at +x), y = up, z = side. Blender is Z-up,
  so every point (x, y, z) is placed at Blender (x, -z, y). The glTF export
  turns it back to Y-up, so in Godot the nose points along +X.

Object names start with a group so the game can treat them differently:
  hull_*   outside of the ship, always shown, solid
  roof_*   top plates, canopy frame, upper hull: hidden when you walk inside
  glass_*  canopy glass: hidden when you walk inside, not solid
  int_*    main deck interior (y 3.0): shown, solid
  deco_*   small painted details (ramp chevrons): shown, not solid
  up_*     upper deck interior (y 6.6): hidden when you walk inside
"""
import math
import os
import sys

import bpy  # noqa: E402 (bpy must come before bmesh when Blender runs as a Python module)
import bmesh
from mathutils import Vector

# ---------------------------------------------------------------- colours
HULL, DARK, BELLY = 0x5a5e63, 0x3b3f44, 0x4a4e52
ORANGE, BLACK, STEEL, SILVER = 0xd9642c, 0x1f2023, 0x8e9296, 0xc9ccce
FLOOR, FLOOR_UP, WALL, WALL2 = 0x5d6064, 0x6a6d70, 0xb8b5ad, 0x9e9c95
LOCKER, FABRIC, TABLE, CONSOLE = 0x80858a, 0x6d704d, 0x938f86, 0x34373a
SCREEN, RED, GREEN = 0xf2a54c, 0xd23a2a, 0x39c46a
CRATE, CRATE2, FRAME = 0x8d8c7b, 0x6d7161, 0xbfc3c6
COWL_W, COWL_D = 0xd3d5d6, 0x3f4347
PLATE1, PLATE2 = 0x6c7176, 0x45494e
GLASS = "glass"
EMISSIVE = {SCREEN, RED, GREEN}

DECK, UP, CEIL, TOPC, CK = 3.0, 6.6, 6.4, 9.4, 8.2

# ---------------------------------------------------------------- buckets
# One Blender object per (group, colour) keeps draw calls low in the game.
BUCKETS = {}


def bucket(group, col):
    key = (group, col)
    if key not in BUCKETS:
        BUCKETS[key] = {"v": [], "f": []}
    return BUCKETS[key]


def emit(group, verts, faces, cols, orient):
    """verts: [(x,y,z)] in sketch axes. faces: [[i..]]. cols: colour per face.
    orient: function(face_center) -> point the face must point AWAY from."""
    # fix winding so every face points outward
    fixed = []
    for f, c in zip(faces, cols):
        pts = [Vector(verts[i]) for i in f]
        n = Vector((0, 0, 0))
        for k in range(len(pts)):
            a, b = pts[k], pts[(k + 1) % len(pts)]
            n.x += (a.y - b.y) * (a.z + b.z)
            n.y += (a.z - b.z) * (a.x + b.x)
            n.z += (a.x - b.x) * (a.y + b.y)
        ctr = sum(pts, Vector((0, 0, 0))) / len(pts)
        if n.length > 1e-12 and n.dot(ctr - Vector(orient(ctr))) < 0:
            f = list(reversed(f))
        fixed.append((f, c))
    used = {}
    for f, c in fixed:
        used.setdefault(c, []).append(f)
    for c, fs in used.items():
        b = bucket(group, c)
        base = len(b["v"])
        b["v"].extend(verts)
        b["f"].extend([[base + i for i in f] for f in fs])


def centroid(verts):
    n = len(verts)
    return tuple(sum(v[k] for v in verts) / n for k in range(3))


# ---------------------------------------------------------------- shapes
def sec(x, half):
    """Mirrored section: half = [(halfwidth, y)] bottom->top. Ring of (z, y)."""
    right = [(-w, y) for w, y in half]
    left = [(w, y) for w, y in reversed(half)]
    return {"x": x, "p": right + left}


def rot(s, k):
    return {"x": s["x"], "p": s["p"][k:] + s["p"][:k]}


def loft(group, secs, capA=True, capB=True, closed=True, col=HULL, paint=None):
    n = len(secs[0]["p"])
    verts, faces, cols = [], [], []
    for s in secs:
        for z, y in s["p"]:
            verts.append((s["x"], y, z))
    axis = []
    for s in secs:
        cz = sum(p[0] for p in s["p"]) / n
        cy = sum(p[1] for p in s["p"]) / n
        axis.append((s["x"], cy, cz))
    for k in range(len(secs) - 1):
        for i in range(n if closed else n - 1):
            a0, a1 = k * n + i, k * n + (i + 1) % n
            b0, b1 = (k + 1) * n + i, (k + 1) * n + (i + 1) % n
            faces.append([a0, b0, b1, a1])
    side_count = len(faces)

    def cap(si):
        c = axis[si]
        ci = len(verts)
        verts.append(c)
        base = si * n
        for i in range(n):
            faces.append([ci, base + i, base + (i + 1) % n])

    if capA:
        cap(0)
    if capB:
        cap(len(secs) - 1)
    for f in faces:
        if paint:
            ctr = centroid([verts[i] for i in f])
            cols.append(paint(*ctr))
        else:
            cols.append(col)
    mid = centroid(axis)
    xs = [s["x"] for s in secs]

    # side faces point away from the section axis; caps away from the middle
    face_idx = {"i": 0}

    def orient_side(ctr):
        x = min(max(ctr.x, min(xs)), max(xs))
        for k in range(len(secs) - 1):
            x0, x1 = secs[k]["x"], secs[k + 1]["x"]
            if (x0 <= x <= x1) or (x1 <= x <= x0):
                t = 0 if x1 == x0 else (x - x0) / (x1 - x0)
                return (x, axis[k][1] + (axis[k + 1][1] - axis[k][1]) * t,
                        axis[k][2] + (axis[k + 1][2] - axis[k][2]) * t)
        return mid

    side = (faces[:side_count], cols[:side_count])
    caps = (faces[side_count:], cols[side_count:])
    emit(group, verts, side[0], side[1], orient_side)
    if caps[0]:
        emit(group, verts, caps[0], caps[1], lambda c: mid)


def hexa(group, c, col):
    """8-corner solid: bottom ring c[0..3], top ring c[4..7]."""
    f = [[0, 1, 2, 3], [4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]]
    ctr = centroid(c)
    emit(group, list(c), f, [col] * 6, lambda p: ctr)


def box(group, x0, x1, y0, y1, z0, z1, col):
    hexa(group, [(x0, y0, z0), (x1, y0, z0), (x1, y0, z1), (x0, y0, z1),
                 (x0, y1, z0), (x1, y1, z0), (x1, y1, z1), (x0, y1, z1)], col)


def cbox(group, x0, x1, y0, y1, z0, z1, c, col):
    """Chamfered box: 8-sided section lofted along x."""
    zc, hw = (z0 + z1) / 2, (z1 - z0) / 2
    ring = [(zc - hw + c, y0), (zc - hw, y0 + c), (zc - hw, y1 - c), (zc - hw + c, y1),
            (zc + hw - c, y1), (zc + hw, y1 - c), (zc + hw, y0 + c), (zc + hw - c, y0)]
    loft(group, [{"x": x0, "p": ring}, {"x": x1, "p": ring}], True, True, True, col)


def cyl(group, a, b, r0, r1=None, seg=10, col=STEEL):
    r1 = r0 if r1 is None else r1
    A, B = Vector(a), Vector(b)
    d = (B - A).normalized()
    up = Vector((0, 1, 0)) if abs(d.y) < 0.9 else Vector((1, 0, 0))
    u = d.cross(up).normalized()
    w = d.cross(u).normalized()
    verts, faces = [], []
    for P, r in ((A, r0), (B, r1)):
        for i in range(seg):
            t = i / seg * math.tau
            verts.append(tuple(P + (u * math.cos(t) + w * math.sin(t)) * r))
    for i in range(seg):
        faces.append([i, (i + 1) % seg, seg + (i + 1) % seg, seg + i])
    faces.append(list(range(seg)))
    faces.append(list(range(seg, 2 * seg)))
    ctr = tuple((A + B) / 2)
    axis_a, axis_b = A, B

    def orient(p):
        # side faces point away from the axis, end caps away from the middle
        t = (p - axis_a).dot(d)
        L = (axis_b - axis_a).length
        if t < 1e-4 or t > L - 1e-4:
            return ctr
        return tuple(axis_a + d * t)

    emit(group, verts, faces, [col] * len(faces), orient)


def bars(group, pts, r, col):
    for i in range(len(pts) - 1):
        cyl(group, pts[i], pts[i + 1], r, r, 6, col)


def blob(group, p, r, col):
    """Small 'light' marker (an octahedron)."""
    x, y, z = p
    v = [(x + r, y, z), (x - r, y, z), (x, y + r, z), (x, y - r, z), (x, y, z + r), (x, y, z - r)]
    f = [[0, 2, 4], [2, 1, 4], [1, 3, 4], [3, 0, 4], [2, 0, 5], [1, 2, 5], [3, 1, 5], [0, 3, 5]]
    emit(group, v, f, [col] * 8, lambda c: p)


# ================================================================= THE SHIP
def build():
    # ---------- lower cargo tub (rounded, carries the main deck) ----------
    TUB = [(3.0, 2.2), (4.6, 2.9), (5.3, 4.0), (5.3, 5.6), (4.9, 6.5), (4.6, 7.0)]
    TS = [
        sec(-29.0, [(2.9, 2.3), (4.4, 2.9), (5.0, 4.0), (5.0, 5.6), (4.7, 6.5), (4.4, 7.0)]),
        sec(-27.0, TUB), sec(12.0, TUB),
        sec(17.0, [(2.4, 2.5), (3.8, 3.1), (4.4, 4.0), (4.4, 5.4), (4.1, 6.3), (3.9, 6.9)]),
        sec(22.0, [(1.5, 3.0), (2.6, 3.5), (3.0, 4.3), (3.0, 5.4), (2.8, 6.2), (2.6, 6.9)]),
        sec(26.0, [(0.6, 4.0), (1.2, 4.4), (1.5, 5.0), (1.5, 5.6), (1.4, 6.2), (1.3, 6.9)]),
    ]

    def tub_paint(x, y, z):
        if y < 2.95:
            return 0x404448
        if 4.1 < y < 5.5 and ((-24 < x < -15) or (-10 < x < -3)):
            return 0x6b7075
        return 0x55595e

    loft("hull", [rot(s, 6) for s in TS], False, False, False, paint=tub_paint)
    loft("hull", [rot(s, 6) for s in TS[4:]], False, True, True, paint=tub_paint)

    # ---------- deck plate: flat arrowhead slab that overhangs the tub ----------
    def slab(x, hb, he, ht, yb, ye, yt):
        return sec(x, [(hb, yb), (he, ye), (he, ye + 0.85), (ht, yt), (ht * 0.42, yt + 0.35)])

    def slab_paint(x, y, z):
        return 0x34383c if y < 7.05 else (0x4c5055 if y < 8.0 else 0x585c61)

    SL = [slab(-29.0, 4.2, 6.4, 4.6, 6.6, 7.15, 9.6), slab(-20.0, 4.6, 7.1, 5.1, 6.5, 7.1, 9.85),
          slab(0.0, 4.6, 6.8, 4.8, 6.5, 7.1, 9.9), slab(12.0, 4.6, 6.2, 4.3, 6.5, 7.1, 9.8),
          slab(16.8, 4.0, 5.2, 3.6, 6.55, 7.1, 9.55)]
    loft("roof", SL, True, False, False, paint=slab_paint)
    SN = [(16.8, 4.0, 5.2, 3.6, 6.55, 7.1, 9.55), (20.0, 3.2, 4.2, 2.9, 6.6, 7.1, 9.25),
          (23.5, 2.4, 3.0, 2.1, 6.7, 7.15, 8.75), (26.5, 1.4, 1.8, 1.25, 6.8, 7.2, 8.05),
          (28.6, 0.5, 0.7, 0.45, 6.9, 7.22, 7.6), (29.3, 0.08, 0.12, 0.08, 6.98, 7.22, 7.3)]
    cw = [2.0, 2.0, 1.8, 1.2, 0.4, 0.06]
    SNs = [{"x": x, "p": [(-cw[k], yt + 0.05), (-ht, yt), (-he, ye + 0.85), (-he, ye), (-hb, yb),
                           (hb, yb), (he, ye), (he, ye + 0.85), (ht, yt), (cw[k], yt + 0.05)]}
           for k, (x, hb, he, ht, yb, ye, yt) in enumerate(SN)]
    loft("hull", SNs, False, True, False, paint=slab_paint)

    # ---------- long framed canopy ----------
    def bub(x, sw, sy, top):
        h = top - sy
        return {"x": x, "p": [(-sw, sy), (-sw * 0.92, sy + h * 0.55), (-sw * 0.55, sy + h * 0.92), (0, top),
                              (sw * 0.55, sy + h * 0.92), (sw * 0.92, sy + h * 0.55), (sw, sy)]}

    CAN = [bub(16.8, 2.0, 9.6, 11.0), bub(19.0, 2.05, 9.35, 11.1), bub(22.0, 1.9, 8.95, 10.65),
           bub(25.0, 1.45, 8.45, 9.75), bub(27.4, 0.8, 7.85, 8.5), bub(28.6, 0.38, 7.62, 7.85)]
    loft("glass", CAN, False, False, False, col=GLASS)
    for i in (0, 6):
        bars("roof", [(s["x"], s["p"][i][1], s["p"][i][0]) for s in CAN], 0.16, FRAME)
    bars("roof", [(s["x"], s["p"][3][1], 0) for s in CAN], 0.1, FRAME)
    for i in (1, 5):
        bars("roof", [(s["x"], s["p"][i][1], s["p"][i][0]) for s in CAN], 0.07, FRAME)
    for k, s in enumerate(CAN[:5]):
        bars("roof", [(s["x"], y, z) for z, y in s["p"]], 0.16 if k == 0 else 0.09, FRAME)

    # ---------- layered top plates, keel spine, sensor mast ----------
    SP = [(-29, 4.6, 9.6), (-20, 5.1, 9.85), (0, 4.8, 9.9), (12, 4.3, 9.8), (16.8, 3.6, 9.55)]

    def sp(x):
        for i in range(len(SP) - 1):
            if x <= SP[i + 1][0]:
                t = (x - SP[i][0]) / (SP[i + 1][0] - SP[i][0])
                return (SP[i][1] + (SP[i + 1][1] - SP[i][1]) * t, SP[i][2] + (SP[i + 1][2] - SP[i][2]) * t)
        return SP[-1][1:]

    def top_pt(x, f, lift):
        ht, yt = sp(x)
        z0, y0 = ht * 0.42, yt + 0.35
        return (z0 + (ht - z0) * f, y0 + (yt - y0) * f + lift)

    def plate(x0, x1, f0, f1, sd, col, lift=0.14):
        a, b2, c, d = top_pt(x0, f0, .02), top_pt(x1, f0, .02), top_pt(x1, f1, .02), top_pt(x0, f1, .02)
        A, B, C, D = top_pt(x0, f0, lift), top_pt(x1, f0, lift), top_pt(x1, f1, lift), top_pt(x0, f1, lift)
        hexa("roof", [(x0, a[1], sd * a[0]), (x1, b2[1], sd * b2[0]), (x1, c[1], sd * c[0]), (x0, d[1], sd * d[0]),
                      (x0, A[1], sd * A[0]), (x1, B[1], sd * B[0]), (x1, C[1], sd * C[0]), (x0, D[1], sd * D[0])], col)

    for sd in (1, -1):
        plate(-26.5, -18.5, 0.05, 0.55, sd, PLATE1)
        plate(-18.0, -10.0, 0.05, 0.85, sd, PLATE2)
        plate(-9.5, -3.0, 0.1, 0.6, sd, PLATE1)
        plate(-2.5, 6.0, 0.55, 0.95, sd, PLATE2)
        plate(6.5, 13.5, 0.05, 0.5, sd, PLATE1)
        plate(-26.5, -20.0, 0.65, 0.95, sd, PLATE2)
    hexa("roof", [(-28.6, 9.95, -1.25), (14.5, 9.95, -1.25), (14.5, 9.95, 1.25), (-28.6, 9.95, 1.25),
                  (-28.6, 10.55, -1.0), (14.0, 10.5, -1.0), (14.0, 10.5, 1.0), (-28.6, 10.55, 1.0)], DARK)
    x = -26.0
    while x < 14:
        box("roof", x, x + 0.25, 10.5, 10.62, -1.0, 1.0, STEEL)
        x += 3.2
    cbox("roof", -2, 3, 10.2, 10.85, -1.0, 1.0, 0.2, DARK)
    cyl("roof", (0.5, 10.85, 0), (0.5, 12.6, 0), 0.07)
    cyl("roof", (-12, 10.2, 0), (-12, 10.45, 0), 1.0, 1.1, 12)
    for sd in (1, -1):
        for i in range(6):
            box("roof", -16 + i * 0.5, -15.75 + i * 0.5, 8.0, 8.6, sd * 7.05 - 0.05, sd * 7.05 + 0.05, BLACK)
        box("roof", -27.5, 12, 7.02, 7.12, 6.5 if sd > 0 else -7.05, 7.05 if sd > 0 else -6.5, DARK)

    # ---------- bolted plates on the tub flanks ----------
    for a, b in ((-26.0, -20.6), (-13.0, -7.6)):
        for sd in (1, -1):
            box("hull", a, b, 4.2, 5.5, 5.3 if sd > 0 else -5.42, 5.42 if sd > 0 else -5.3, DARK)

    # ---------- inner lining + exposed frames in the hold ----------
    def lin(pr):
        return [(max(w - 0.3, 0.2), y + 0.2) for w, y in pr]

    loft("int", [rot(s, 6) for s in [sec(-28.9, lin(TUB)), sec(-27.0, lin(TUB)), sec(12.0, lin(TUB)),
                                     sec(16.9, lin([(2.4, 2.5), (3.8, 3.1), (4.4, 4.0), (4.4, 5.4), (4.1, 6.3), (3.9, 6.9)]))]],
         False, False, False, col=WALL2)
    x = -27.6
    while x < -7:
        p = sec(x, lin(TUB))["p"]
        bars("int", [(x, y, z) for z, y in p[1:-1]], 0.11, DARK)
        x += 1.8

    # ---------- rear face with the ramp door opening ----------
    rear_wall(TS[0])
    box("hull", -29.3, -28.8, 6.6, 7.0, -3.0, 3.0, ORANGE)
    for z in (3.0, -3.0):
        box("hull", -29.3, -28.8, 2.5, 7.0, z - 0.3, z + 0.3, DARK)

    # ---------- side doors (Cutlass pair), slid open, fold-out step ----------
    for sd in (1, -1):
        z = sd * 5.3
        lo, hi = sorted((z - 0.06, z + sd * 0.08))
        box("hull", 2.0, 4.0, 3.0, 5.2, lo, hi, BLACK)
        lo, hi = sorted((z + sd * 0.06, z + sd * 0.18))
        box("hull", 4.1, 6.1, 3.05, 5.15, lo, hi, DARK)
        lo, hi = sorted((z - 0.06, z + sd * 0.16))
        box("hull", 1.8, 4.2, 5.2, 5.4, lo, hi, ORANGE)
        for xx in (1.8, 4.0):
            box("hull", xx, xx + 0.2, 3.0, 5.4, lo, hi, ORANGE)
        lo, hi = sorted((z - sd * 0.3, z + sd * 0.8))
        box("hull", 2.2, 3.8, 2.1, 2.25, lo, hi, STEEL)

    # ---------- twin outrigger engine nacelles (white cowls) ----------
    for sd in (1, -1):
        pz, py, R0, N = sd * 11.2, 8.6, 2.5, 12

        def ring(x, rr):
            return {"x": x, "p": [(pz + math.cos((i + 0.5) / N * math.tau) * rr,
                                   py + math.sin((i + 0.5) / N * math.tau) * rr * 0.92) for i in range(N)]}

        def cowl(x, y, z):
            return COWL_W if y > py - 0.2 else COWL_D

        loft("hull", [ring(-14.8, R0 * .72), ring(-15.6, R0 * .95), ring(-17.5, R0), ring(-25.0, R0), ring(-26.2, R0 * .94)],
             False, False, True, paint=cowl)
        loft("hull", [ring(-14.85, R0 * .6), ring(-14.7, R0 * .6)], True, True, True, col=BLACK)
        loft("hull", [ring(-26.1, R0 * .86), ring(-29.4, R0 * .9), ring(-30.4, R0 * .82)], False, False, True, col=STEEL)
        loft("hull", [ring(-30.35, R0 * .66), ring(-30.45, R0 * .66)], True, True, True, col=BLACK)
        loft("hull", [ring(-21.2, R0 + .08), ring(-19.8, R0 + .08)], True, True, True, col=DARK)
        loft("hull", [ring(-27.6, R0 * .92), ring(-27.2, R0 * .92)], True, True, True, col=DARK)
        lo, hi = sorted((pz + sd * (R0 - 0.05), pz + sd * (R0 + 0.06)))
        box("hull", -17.2, -16.6, py + 0.2, py + 1.6, lo, hi, ORANGE)
        hexa("hull", [(-25.5, 7.6, sd * 6.6), (-18.5, 7.6, sd * 6.6), (-19.0, 7.9, sd * 9.0), (-25.0, 7.9, sd * 9.0),
                      (-25.5, 9.4, sd * 6.6), (-18.5, 9.4, sd * 6.6), (-19.0, 9.3, sd * 9.0), (-25.0, 9.3, sd * 9.0)], HULL)
        cyl("hull", (-22, 8.6, sd * 8.6), (-22, 8.6, sd * 9.2), 1.2, 1.2, 12, DARK)

    # ---------- side wings folded down as landing struts ----------
    for sd in (1, -1):
        zi, zo, th = sd * 6.0, sd * 8.4, sd * 0.5
        hexa("hull", [(5.0, 6.9, zi), (15.5, 6.9, zi), (14.0, 1.4, zo), (6.6, 1.4, zo),
                      (5.0, 6.9, zi + th), (15.5, 6.9, zi + th), (14.0, 1.4, zo + th), (6.6, 1.4, zo + th)], HULL)
        hexa("hull", [(15.5, 6.9, zi), (16.4, 6.6, zi), (14.6, 1.4, zo), (14.0, 1.4, zo),
                      (15.5, 6.9, zi + th), (16.4, 6.6, zi + th), (14.6, 1.4, zo + th), (14.0, 1.4, zo + th)], DARK)
        hexa("hull", [(7.2, 5.2, zi + sd * .55), (13.8, 5.2, zi + sd * .55), (13.2, 3.0, zi + sd * 1.5), (7.8, 3.0, zi + sd * 1.5),
                      (7.2, 5.2, zi + sd * .63), (13.8, 5.2, zi + sd * .63), (13.2, 3.0, zi + sd * 1.58), (7.8, 3.0, zi + sd * 1.58)], DARK)
        cyl("hull", (5.6, 6.6, zi + sd * .25), (15.0, 6.6, zi + sd * .25), 0.32, 0.32, 10)
        cbox("hull", 8.6, 12.0, 0.8, 1.5, zo - .35 + sd * .25, zo + .35 + sd * .25, 0.08, DARK)
        cyl("hull", (10.3, 1.0, zo + sd * .25), (10.3, 0.22, zo + sd * .25), 0.22)
        cbox("hull", 9.0, 11.8, 0.0, 0.24, zo - .7 + sd * .25, zo + .7 + sd * .25, 0.06, DARK)
        blob("hull", (15.8, 6.4, zo * 0.8), 0.16, RED if sd > 0 else GREEN)

    # ---------- rear legs + nose leg, all standing on the ground ----------
    def leg(x, z, top):
        box("hull", x - .4, x + .4, 1.3, top, z - .4, z + .4, DARK)
        cyl("hull", (x, 1.3, z), (x + .55, .25, z), 0.2)
        cyl("hull", (x - .25, top - .2, z), (x + .5, .6, z), 0.08, 0.08, 10, ORANGE)
        cbox("hull", x - .4, x + 1.4, 0.0, 0.25, z - .65, z + .65, 0.06, DARK)

    leg(21.5, 0, 3.2)
    leg(-22, 3.6, 2.5)
    leg(-22, -3.6, 2.5)

    # ---------- rear ramp (down). Foot lip sits flush with the ground so you can walk up ----------
    hexa("hull", [(-29.0, 2.75, -2.6), (-29.0, 2.75, 2.6), (-35.4, -0.12, 2.6), (-35.4, -0.12, -2.6),
                  (-29.0, 3.0, -2.6), (-29.0, 3.0, 2.6), (-35.4, 0.04, 2.6), (-35.4, 0.04, -2.6)], BELLY)
    slope = (3.0 - 0.04) / 6.4
    for i in range(-2, 3):
        z = i * 1.0
        for (xa, xb) in ((-34.8, -34.2),):
            ya, yb = 0.04 + (xa + 35.4) * slope, 0.04 + (xb + 35.4) * slope
            hexa("deco", [(xa, ya + .01, z - .25), (xa, ya + .01, z + .05), (xb, yb + .01, z + .35), (xb, yb + .01, z + .05),
                          (xa, ya + .03, z - .25), (xa, ya + .03, z + .05), (xb, yb + .03, z + .35), (xb, yb + .03, z + .05)], ORANGE)
    for z in (-2.65, 2.65):
        cyl("hull", (-29.4, 6.0, z), (-32.8, 1.25, z), 0.13)

    # ================= INTERIOR: MAIN DECK (y 3.0) =================
    box("int", -29.0, 17.0, DECK - 0.2, DECK, -4.4, 4.4, FLOOR)
    hexa("int", [(17.0, DECK - .2, -3.6), (17.0, DECK - .2, 3.6), (20.5, DECK - .2, 2.2), (20.5, DECK - .2, -2.2),
                 (17.0, DECK, -3.6), (17.0, DECK, 3.6), (20.5, DECK, 2.2), (20.5, DECK, -2.2)], FLOOR)

    def tw(x, y0, y1, door_z, group="int", hw=5.0):
        """Transverse wall with a 1.4 m x 2.2 m door."""
        dz0, dz1 = door_z - 0.7, door_z + 0.7
        box(group, x - .1, x + .1, y0, y1, -hw, dz0, WALL2)
        box(group, x - .1, x + .1, y0, y1, dz1, hw, WALL2)
        box(group, x - .1, x + .1, y0 + 2.2, y1, dz0, dz1, WALL2)
        box(group, x - .22, x + .22, y0, y0 + 2.35, dz0 - .16, dz0, DARK)
        box(group, x - .22, x + .22, y0, y0 + 2.35, dz1, dz1 + .16, DARK)
        box(group, x - .22, x + .22, y0 + 2.2, y0 + 2.36, dz0, dz1, ORANGE)

    tw(-6.0, DECK, CEIL, 2.0, hw=4.5)
    tw(0.0, DECK, CEIL, 2.0)
    tw(13.0, DECK, CEIL, 0.0)

    def lw(x0, x1, y0, y1, group="int"):
        box(group, x0, x1, y0, y1, 1.15, 1.27, WALL)

    lw(-6, -2.2, DECK, CEIL)
    lw(-0.8, 0, DECK, CEIL)
    lw(6.0, 7.2, DECK, CEIL)
    lw(8.6, 13, DECK, CEIL)
    box("int", 5.95, 6.1, DECK, CEIL, -5.0, 1.2, WALL)

    # hold: crates on the grid, rover, crane, catwalk + ladder
    def crate(x, z, y=DECK, col=CRATE):
        cbox("int", x, x + 1.25, y, y + 1.25, z, z + 1.25, 0.06, col)
        box("int", x + .1, x + 1.15, y + .56, y + .68, z - .02, z + 1.27, ORANGE)

    for i, (x, z) in enumerate([(-20, -4.0), (-18.6, -4.0), (-17.2, -4.0), (-20, -2.6), (-18.6, -2.6), (-15.8, -4.0),
                                (-11.5, 2.9), (-10.1, 2.9), (-11.5, 1.5)]):
        crate(x, z, DECK, CRATE if i % 3 else CRATE2)
    crate(-20, -4.0, DECK + 1.25)
    crate(-18.6, -4.0, DECK + 1.25, CRATE2)
    crate(-11.5, 2.9, DECK + 1.25)
    cbox("int", -26.5, -22.4, DECK + .6, DECK + 1.5, -1.05, 1.05, 0.2, LOCKER)   # rover
    cbox("int", -25.6, -23.9, DECK + 1.5, DECK + 2.15, -.95, .95, 0.15, DARK)
    box("int", -23.0, -22.4, DECK + 1.5, DECK + 1.6, -1.0, 1.0, ORANGE)
    for x, z in ((-25.9, 1.05), (-25.9, -1.25), (-23.0, 1.05), (-23.0, -1.25)):
        cyl("int", (x, DECK + .45, z), (x, DECK + .45, z + .2), .45, .45, 10, BLACK)
    box("up", -27.5, -7, 9.0, 9.2, -.3, .3, STEEL)                                 # crane rail
    cbox("up", -17.5, -16.3, 8.4, 9.0, -.5, .5, .08, ORANGE)
    box("up", -27.0, -6.2, UP - .15, UP, -5.1, -3.7, STEEL)                         # catwalk
    x = -27.0
    while x <= -6.5:
        cyl("up", (x, UP, -3.7), (x, UP + 1.05, -3.7), 0.035, 0.035, 6, ORANGE)
        x += 1.5
    box("up", -27.0, -6.2, UP + 1.0, UP + 1.1, -3.75, -3.65, ORANGE)
    for x in (-7.4, -6.8):
        box("int", x - .04, x + .04, DECK, UP, -3.6, -3.5, STEEL)
    y = DECK + .3
    while y < UP:
        box("int", -7.4, -6.8, y, y + .04, -3.6, -3.5, STEEL)
        y += .3
    # engineering x -6..0
    cyl("int", (-5.4, DECK + 1.1, -2.8), (-1.0, DECK + 1.1, -2.8), .95, .95, 12)
    cbox("int", -5.2, -1.2, DECK, DECK + .2, -3.8, -1.8, .05, DARK)
    cbox("int", -5.8, -4.8, DECK, DECK + 2.8, -.6, .9, .06, LOCKER)
    cbox("int", -1.2, -.2, DECK, DECK + 2.8, -.6, .9, .06, LOCKER)
    cyl("int", (-5.8, CEIL - .4, -4.3), (-.2, CEIL - .4, -4.3), .14, .14, 8, ORANGE)
    cyl("int", (-5.8, CEIL - .75, -4.4), (-.2, CEIL - .75, -4.4), .1, .1, 8, STEEL)
    for z in (-4.6, -3.8):
        box("int", -4.3, -4.2, DECK, UP + 1.0, z, z + .08, STEEL)
    # suit room / airlock x 0..6
    for x in (0.3, 1.15, 4.2, 5.05):
        cbox("int", x, x + .8, DECK, DECK + 2.1, -4.45, -3.7, .04, LOCKER)
        box("int", x + .58, x + .66, DECK + .7, DECK + 1.5, -3.72, -3.66, ORANGE)
    box("int", 1.6, 4.4, DECK + .42, DECK + .55, -1.2, -.4, STEEL)
    # galley / mess x 6..13
    cbox("int", 12.0, 12.85, DECK, DECK + 1.0, -4.5, -.6, .05, LOCKER)
    box("int", 12.0, 12.85, DECK + 1.0, DECK + 1.06, -4.5, -.6, STEEL)
    cbox("int", 8.0, 10.4, DECK + .72, DECK + .8, -3.6, -1.4, .05, TABLE)
    cyl("int", (9.2, DECK, -2.5), (9.2, DECK + .72, -2.5), .1)
    cbox("int", 8.0, 10.4, DECK, DECK + .45, -4.5, -3.9, .05, FABRIC)
    cbox("int", 8.0, 10.4, DECK, DECK + .45, -1.1, -.6, .05, FABRIC)
    # port strip: storage benches + pipe run
    cyl("int", (-6, CEIL - .3, 4.3), (13, CEIL - .3, 4.3), .12, .12, 8, ORANGE)
    x = 6.6
    while x < 12.5:
        cbox("int", x, x + 1.8, DECK, DECK + .9, 3.1, 4.3, .05, LOCKER)
        x += 2.2
    # bridge x 13..17
    cbox("int", 13.6, 16.8, DECK, DECK + 1.0, -3.8, -2.4, .05, CONSOLE)
    box("int", 14.0, 16.4, DECK + 1.0, DECK + 1.03, -3.5, -2.7, SCREEN)
    cbox("int", 15.6, 16.3, DECK, DECK + .5, -.35, .35, .05, CONSOLE)
    cbox("int", 15.4, 15.65, DECK + .4, DECK + 1.5, -.35, .35, .05, CONSOLE)

    # ================= INTERIOR: UPPER DECK (y 6.6) =================
    box("up", -6.0, 17.0, CEIL, UP, -6.2, 6.2, FLOOR_UP)
    hexa("up", [(17.0, CK - .2, -2.0), (17.0, CK - .2, 2.0), (26.5, CK - .2, .9), (26.5, CK - .2, -.9),
                (17.0, CK, -2.0), (17.0, CK, 2.0), (26.5, CK, .9), (26.5, CK, -.9)], FLOOR_UP)
    for i in range(5):
        box("up", 15.0 + i * .4, 15.4 + i * .4, UP, UP + .32 * (i + 1), -.8, .8, STEEL)
    for x in (21.6, 19.4):
        cbox("up", x - .4, x + .4, CK, CK + .5, -.4, .4, .05, CONSOLE)
        cbox("up", x - .6, x - .3, CK + .4, CK + 1.5, -.4, .4, .05, CONSOLE)
    hexa("up", [(23.0, CK, -1.1), (23.0, CK, 1.1), (24.6, CK, .8), (24.6, CK, -.8),
                (23.0, CK + .9, -1.1), (23.0, CK + .9, 1.1), (24.2, CK + 1.15, .8), (24.2, CK + 1.15, -.8)], CONSOLE)
    box("up", 23.05, 23.1, CK + .6, CK + .85, -.8, .8, SCREEN)
    for sd in (-1, 1):
        cbox("up", 18.6, 22.6, CK + .55, CK + .8, 1.0 if sd > 0 else -1.35, 1.35 if sd > 0 else -1.0, .03, CONSOLE)
    tw(2.0, UP, TOPC, 2.0, "up", 4.3)
    tw(8.0, UP, TOPC, 2.0, "up", 4.3)
    box("up", -6, 1.9, UP, TOPC, 1.15, 1.27, WALL)
    box("up", 3.4, 7.9, UP, TOPC, 1.15, 1.27, WALL)
    box("up", 9.4, 14.0, UP, TOPC, 1.15, 1.27, WALL)
    for y in (UP + .5, UP + 1.7):                       # crew bunks
        for x in (-5.6, -3.4, -1.2):
            cbox("up", x, x + 2.0, y, y + .22, -4.2, -3.2, .05, STEEL)
            cbox("up", x + .05, x + 1.95, y + .22, y + .38, -4.15, -3.25, .06, FABRIC)
    cbox("up", 3.2, 6.6, UP, UP + .6, -2.6, -1.2, .05, FABRIC)  # med bay / respawn bed
    cbox("up", 3.2, 3.8, UP + .6, UP + 1.5, -2.6, -1.2, .05, CONSOLE)
    cbox("up", 2.4, 7.6, UP, UP + 2.1, -4.2, -3.7, .05, LOCKER)
    box("up", 4.2, 5.8, UP + 1.0, UP + 1.6, -3.72, -3.68, GREEN)
    cbox("up", 10.6, 13.6, UP, UP + .55, -4.2, -2.4, .05, FABRIC)  # captain cabin
    cbox("up", 8.6, 10.0, UP + .72, UP + .8, -1.2, .6, .05, TABLE)
    cbox("up", 8.6, 10.0, UP, UP + .72, -1.2, -.9, .05, DARK)


def rear_wall(s0):
    """Rear bulkhead (outline of the tub) with a 5.4 m x 3.9 m ramp opening, built with a boolean."""
    ring = [(p[0], p[1]) for p in s0["p"]]
    me = bpy.data.meshes.new("rear_tmp")
    bm = bmesh.new()
    bot = [bm.verts.new(to_b((-29.1, y, z))) for z, y in ring]
    top = [bm.verts.new(to_b((-28.9, y, z))) for z, y in ring]
    bm.faces.new(bot)
    bm.faces.new(list(reversed(top)))
    n = len(ring)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new([bot[i], bot[j], top[j], top[i]])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new("rear_tmp", me)
    bpy.context.scene.collection.objects.link(ob)
    cut_me = bpy.data.meshes.new("cut_tmp")
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bm.to_mesh(cut_me)
    bm.free()
    cut = bpy.data.objects.new("cut_tmp", cut_me)
    bpy.context.scene.collection.objects.link(cut)
    # hole: z -2.7..2.7, y 2.7..6.6, through x
    c = to_b((-29.0, (2.7 + 6.6) / 2, 0))
    cut.location = c
    cut.scale = (1.0, 5.4, 3.9)
    mod = ob.modifiers.new("hole", "BOOLEAN")
    mod.operation = "DIFFERENCE"
    mod.object = cut
    mod.solver = "EXACT"
    dg = bpy.context.evaluated_depsgraph_get()
    ev = ob.evaluated_get(dg)
    m2 = ev.to_mesh()
    verts = [from_b(v.co) for v in m2.vertices]
    faces = [list(p.vertices) for p in m2.polygons]
    ev.to_mesh_clear()
    bpy.data.objects.remove(ob)
    bpy.data.objects.remove(cut)
    bpy.data.meshes.remove(me)
    bpy.data.meshes.remove(cut_me)
    # the boolean already gives outward normals; keep them by orienting from far inside the solid
    b = bucket("hull", DARK)
    base = len(b["v"])
    b["v"].extend(verts)
    b["f"].extend([[base + i for i in f] for f in faces])


def to_b(p):
    x, y, z = p
    return Vector((x, -z, y))


def from_b(v):
    return (v.x, v.z, -v.y)


# ---------------------------------------------------------------- Blender side
def material(col):
    name = "glass" if col == GLASS else "c_%06x" % col
    m = bpy.data.materials.get(name)
    if m:
        return m
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    if col == GLASS:
        rgb = (0x8f / 255, 0xb0 / 255, 0xbf / 255)
        bsdf.inputs["Alpha"].default_value = 0.3
        try:
            m.surface_render_method = "BLENDED"
        except Exception:
            m.blend_method = "BLEND"
    else:
        rgb = tuple(((col >> s) & 255) / 255 for s in (16, 8, 0))
    # Blender colours are linear; the hex values are sRGB
    lin = tuple(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in rgb)
    bsdf.inputs["Base Color"].default_value = (*lin, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.85
    if col in EMISSIVE:
        bsdf.inputs["Emission Color"].default_value = (*lin, 1.0)
        bsdf.inputs["Emission Strength"].default_value = 2.0
    m.diffuse_color = (*lin, 1.0 if col != GLASS else 0.3)
    return m


def make_objects():
    coll = bpy.data.collections.get("Brask")
    if coll:
        for ob in list(coll.objects):
            bpy.data.objects.remove(ob, do_unlink=True)
    else:
        coll = bpy.data.collections.new("Brask")
        bpy.context.scene.collection.children.link(coll)
    root = bpy.data.objects.new("Brask", None)
    coll.objects.link(root)
    count = 0
    for (group, col), b in sorted(BUCKETS.items(), key=lambda kv: (kv[0][0], str(kv[0][1]))):
        name = "%s_%s" % (group, "glass" if col == GLASS else "%06x" % col)
        me = bpy.data.meshes.new(name)
        me.from_pydata([to_b(v) for v in b["v"]], [], b["f"])
        me.validate()
        bm = bmesh.new()
        bm.from_mesh(me)
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)  # weld so outlines push out cleanly
        bm.to_mesh(me)
        bm.free()
        for p in me.polygons:
            p.use_smooth = True
        me.materials.append(material(col))
        ob = bpy.data.objects.new(name, me)
        ob.parent = root
        coll.objects.link(ob)
        count += len(me.polygons)
    return root, count


def main():
    BUCKETS.clear()
    build()
    root, faces = make_objects()
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    if args:
        out = args[0]
    elif bpy.data.filepath:
        out = bpy.path.abspath("//brask.glb")
    else:
        out = os.path.join(os.path.expanduser("~"), "brask.glb")
    # export only the Brask (not Blender's default cube, camera or light)
    for ob in bpy.context.scene.objects:
        ob.select_set(ob == root or ob.parent == root)
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_yup=True,
                              export_apply=True, use_selection=True)
    print("Brask built: %d objects, %d faces -> %s" % (len(BUCKETS), faces, out))


if __name__ == "__main__":
    main()
