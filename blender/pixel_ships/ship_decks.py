"""Decks of a ship from her plan (any ship): walls, sills, floors, linings, service passages, furniture from the maker kit, and
the ground plan the game walks on. One plan makes both, so what looks open is open.

Soup   = quick geometry: everything of one paint goes into one mesh
Deck   = one storey: rooms (shapely polygons in ship metres, x to the nose, y to her LEFT here = Blender's y), its doors
Walk   = the same storey as a small picture: R room number (0 = solid), G height of the floor there
"""
import math
import os
import random
import sys

import bpy
import bmesh
import numpy as np
from mathutils import Matrix, Vector
from mathutils.geometry import tessellate_polygon
from shapely import affinity
from shapely.geometry import LineString, Point, Polygon, box as sbox
from shapely.ops import unary_union

HERE = os.path.dirname(os.path.abspath(__file__))
B_ = os.path.join(HERE, "..")
for p in (HERE, os.path.join(B_, "pixel_critters"), os.path.join(B_, "pixel_town")):
    if p not in sys.path:
        sys.path.insert(0, p)
for p in ("brask-props-kit", "brask-maker-kit/src", "brask-rooms/src"):
    q = os.path.join(B_, p)
    if q not in sys.path:
        sys.path.append(q)
import critters as C  # noqa: E402

WALL_H = 0.85           # inner walls and the near side end here: low enough to see him behind them
DOOR_W, HATCH_W = 1.10, 0.76
TALL = 2.45             # the far side stands to here


def geoms(p):
    if p.is_empty:
        return []
    return [g for g in (p.geoms if hasattr(p, "geoms") else [p]) if g.geom_type == "Polygon" and g.area > 1e-4]


def flip(p):
    """plan (y to her right) -> Blender (y to her left)"""
    return affinity.scale(p, 1, -1, origin=(0, 0))


class Soup:
    def __init__(self, b):
        self.b, self.d = b, {}

    def add(self, m, V, F):
        v, f = self.d.setdefault(m.name, (m, [], []))[1:]
        n = len(v)
        v.extend(tuple(p) for p in V)
        f.extend(tuple(i + n for i in q) for q in F)

    BOXF = [(0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4), (2, 6, 7, 3), (0, 4, 6, 2), (1, 3, 7, 5)]

    def box(self, x0, x1, y0, y1, z0, z1, m, rot=0.0, at=None):
        P = [Vector((x, y, z)) for x in sorted((x0, x1)) for y in sorted((y0, y1)) for z in sorted((z0, z1))]
        if rot or at:
            c = Vector(at) if at else Vector(((x0 + x1) / 2, (y0 + y1) / 2, 0))
            if at:
                P = [Matrix.Rotation(rot, 3, "Z") @ p + c for p in P]
            else:
                P = [Matrix.Rotation(rot, 3, "Z") @ (p - c) + c for p in P]
        self.add(m, P, self.BOXF)

    def quad(self, pts, m):
        self.add(m, pts, [tuple(range(len(pts)))])

    def slab(self, a, b, c, d, t, m):
        """a leaning plate: four corners and a thickness"""
        a, b, c, d = map(Vector, (a, b, c, d))
        n = (b - a).cross(d - a).normalized() * t
        V = [a, b, c, d, a + n, b + n, c + n, d + n]
        self.add(m, V, [(3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)])

    def rod(self, a, b, r, m, n=8):
        a, b = Vector(a), Vector(b)
        w = (b - a).normalized()
        u = w.cross(Vector((0, 0, 1)) if abs(w.z) < 0.9 else Vector((1, 0, 0))).normalized()
        v = w.cross(u)
        R = [u * math.cos(2 * math.pi * i / n) * r + v * math.sin(2 * math.pi * i / n) * r for i in range(n)]
        V = [a + q for q in R] + [b + q for q in R]
        self.add(m, V, [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)] + [tuple(range(n - 1, -1, -1)), tuple(range(n, 2 * n))])

    def poly(self, p, z0, z1, side, top=None):
        """a flat plan shape (holes too) stood up from z0 to z1"""
        for g in geoms(p):
            g = g.simplify(0.004)
            rings = [list(g.exterior.coords)[:-1]] + [list(i.coords)[:-1] for i in g.interiors]
            flat = [c for r in rings for c in r]
            tri = tessellate_polygon([[Vector((x, y, 0)) for x, y in r] for r in rings])
            up = []
            for t in tri:
                (ax, ay), (bx, by), (cx, cy) = (flat[i] for i in t)
                up.append(t if (bx - ax) * (cy - ay) - (by - ay) * (cx - ax) > 0 else t[::-1])
            self.add(top or side, [(x, y, z1) for x, y in flat], up)
            for r in rings:
                n = len(r)
                ccw = sum(r[i][0] * r[(i + 1) % n][1] - r[(i + 1) % n][0] * r[i][1] for i in range(n)) > 0
                if r is not rings[0]:
                    ccw = not ccw
                V = [(x, y, z0) for x, y in r] + [(x, y, z1) for x, y in r]
                F = [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)]
                self.add(side, V, F if ccw else [q[::-1] for q in F])

    def done(self):
        out = []
        for k, (m, V, F) in self.d.items():
            me = bpy.data.meshes.new("soup_" + k)
            me.from_pydata(V, [], F)
            me.materials.append(m)
            o = bpy.data.objects.new("soup_" + k, me)
            bpy.context.scene.collection.objects.link(o)
            C.attach(o, self.b.root)
            out.append(o)
        self.d = {}
        return out


# ------------------------------------------------------------------ cutting what is already modelled
def clip(o, planes, cap=None):
    """keep only what lies behind every plane (point, normal); cap = the cut faces are closed in this paint"""
    me = o.data
    me.transform(o.matrix_world)
    o.matrix_world = Matrix()
    bm = bmesh.new()
    bm.from_mesh(me)
    for co, no in planes:
        g = bm.verts[:] + bm.edges[:] + bm.faces[:]
        if not g:
            break
        r = bmesh.ops.bisect_plane(bm, geom=g, plane_co=co, plane_no=no, clear_outer=True)
        ce = [e for e in r["geom_cut"] if isinstance(e, bmesh.types.BMEdge)]
        if cap is not None and ce:
            f = bmesh.ops.holes_fill(bm, edges=ce, sides=0)["faces"]
            if cap.name not in [x.name for x in me.materials if x]:
                me.materials.append(cap)
            i = [x.name if x else "" for x in me.materials].index(cap.name)
            for q in f:
                q.material_index, q.smooth = i, False
    n = len(bm.faces)
    bm.to_mesh(me)
    bm.free()
    if n == 0:
        bpy.data.objects.remove(o, do_unlink=True)
        return None
    return o


# ------------------------------------------------------------------ the maker's kit as furniture
_KIT = {}


def kit_things():
    if _KIT:
        return _KIT
    import parts7 as P, parts8, parts9, parts as a, parts2 as b, parts3 as c, parts4 as d, parts5 as e, parts6 as f  # noqa: E401,F401
    for mod in (c, d, e, f):                                  # their sample walls and floors stay out
        for k, fn in (("hull_bay", lambda m, W=1.5, deck=1.3, mid_rib=False: W), ("deck", lambda m, *a, **k: None),
                      ("lined_wall", lambda m, x0, x1, H=2.5, y=0., t=.1, holes=(), frames=True: x1 - x0)):
            if hasattr(mod, k):
                setattr(mod, k, fn)
    b.wall = lambda m, W=1.4, H=2.3, y=.2: None
    for q in (a.PARTS, b.PARTS2, c.PARTS3, d.PARTS4, e.PARTS5, f.PARTS6, P.MODULES):
        _KIT.update(q)
    _KIT["_mats"] = P.mats
    return _KIT


class Things:
    """furniture: made once, copied wherever it stands"""
    def __init__(self, b, cap):
        import klib
        klib.MATS.clear()
        self.b, self.cap, self.kit = b, cap, kit_things()
        self.m = self.kit["_mats"]()
        self.made, self.all = {}, []

    def _make(self, n):
        if n in self.made:
            return self.made[n]
        before = set(bpy.data.objects)
        self.kit[n](self.m)
        new = [o for o in bpy.data.objects if o not in before]
        bpy.context.view_layer.update()
        dg = bpy.context.evaluated_depsgraph_get()
        bm = bmesh.new()
        mats = []
        for o in new:
            if o.type not in ("MESH", "CURVE", "FONT") or o.name == "GROUND":
                continue
            me = bpy.data.meshes.new_from_object(o.evaluated_get(dg), depsgraph=dg)
            me.transform(o.matrix_world)
            for p in me.polygons:
                mt = me.materials[p.material_index] if me.materials else None
                if mt not in mats:
                    mats.append(mt)
            idx = [mats.index(x) if x in mats else 0 for x in me.materials] or [0]
            for p in me.polygons:
                p.material_index = idx[min(p.material_index, len(idx) - 1)]
            bm.from_mesh(me)
            bpy.data.meshes.remove(me)
        for o in new:
            bpy.data.objects.remove(o, do_unlink=True)
        me = bpy.data.meshes.new("kit_" + n)
        bm.to_mesh(me)
        bm.free()
        for x in mats:
            me.materials.append(x)
        v = np.empty(len(me.vertices) * 3, np.float32)
        me.vertices.foreach_get("co", v)
        v = v.reshape(-1, 3)
        self.made[n] = (me, v.min(0), v.max(0))
        return self.made[n]

    def put(self, n, x, y, z, rot, wall=True, top=None, sc=(1, 1, 1), up=0.0):
        """rot 0: back to her left side, 90: back to the stern, 180: right, -90: nose. wall: (x, y) is on that wall"""
        me, lo, hi = self._make(n)
        o = bpy.data.objects.new(n, me.copy())
        bpy.context.scene.collection.objects.link(o)
        off = Vector((-(lo[0] + hi[0]) / 2, -hi[1] if wall else -(lo[1] + hi[1]) / 2, -min(lo[2], 0.0) * 0 + up))
        o.matrix_world = Matrix.Translation((x, y, z)) @ Matrix.Rotation(math.radians(rot), 4, "Z") @ Matrix.Diagonal((*sc, 1)) @ Matrix.Translation(off)
        if top is not None:
            o = clip(o, [((0, 0, z + top), (0, 0, 1))], self.cap)
            if o is None:
                return None
        C.attach(o, self.b.root)
        self.all.append(o)
        d = (Vector((hi[0] - lo[0], hi[1] - lo[1], 0)))
        w, dp = d.x * sc[0], d.y * sc[1]
        q = sbox(-w / 2, -dp if wall else -dp / 2, w / 2, 0 if wall else dp / 2)
        q = affinity.translate(affinity.rotate(q, rot, origin=(0, 0)), x, y)
        return q if lo[2] + up < 1.3 and hi[2] + up > 0.2 else None


# ------------------------------------------------------------------ one storey
class Deck:
    def __init__(self, soup, z, rooms, doors, floors=None, half=0.06):
        """rooms {id: (kind, polygon in Blender metres)}, doors [(a, b, (x, y), 'd'|'h')]"""
        self.s, self.z, self.rooms, self.half = soup, z, rooms, half
        self.fz = floors or {}
        self.rng = random.Random(7)
        self.blocks = []                       # furniture, polygons
        self.all = unary_union([p for _, p in rooms.values()])
        self.doors = [self._door(*d) for d in doors]
        self.gaps = unary_union([d["gap"] for d in self.doors]) if self.doors else Polygon()
        inner = unary_union([p.buffer(-half, join_style=2) for _, p in rooms.values()])
        self.wall = self.all.buffer(0.10, join_style=2).difference(inner)
        self.open = self.wall.difference(self.gaps)

    def _door(self, a, b, p, t):
        """which way its wall runs, and the hole in it"""
        pt = Point(p)
        best = None
        for r in (a, b):
            q = self.rooms[r][1]
            for g in geoms(q):
                for ring in [g.exterior, *g.interiors]:
                    c = list(ring.coords)
                    for u, v in zip(c, c[1:]):
                        L = math.dist(u, v)
                        if L < 0.5:
                            continue
                        d = LineString([u, v]).distance(pt)
                        if best is None or d < best[0] - 0.01:
                            best = (d, math.atan2(v[1] - u[1], v[0] - u[0]))
        ang = best[1]
        w = DOOR_W if t == "d" else HATCH_W
        deep = 0.42 if best[0] < 0.4 else 0.75
        gap = affinity.translate(affinity.rotate(sbox(-w / 2, -deep, w / 2, deep), math.degrees(ang), origin=(0, 0)), *p)
        return {"a": a, "b": b, "p": p, "t": t, "w": w, "ang": ang, "gap": gap, "z": max(self.fz.get(a, self.z), self.fz.get(b, self.z))}

    def walls(self, m, top, far=None, low=None):
        """far: polygon where walls stand low to a sill only (panels taken off)"""
        w = self.open
        if low is not None:
            self.s.poly(w.intersection(low), self.z - 0.05, self.z + 0.14, m, top)
            w = w.difference(low)
        self.s.poly(w, self.z - 0.05, self.z + WALL_H, m, top)

    def door_frames(self, frame, sill, mark, lamp):
        for d in self.doors:
            c, sn = math.cos(d["ang"]), math.sin(d["ang"])
            x, y = d["p"]
            z = d["z"]
            T = 0.15 if d["t"] == "d" else 0.12
            for s in (-1, 1):
                k = s * (d["w"] / 2 + 0.05)
                self.s.box(-0.08, 0.08, -T, T, z - 0.05, z + WALL_H + 0.07, frame, d["ang"], (x + c * k, y + sn * k, 0))
                self.s.box(-0.04, 0.04, -T - 0.012, T + 0.012, z + 0.45, z + 0.66, lamp if d["t"] == "d" else mark, d["ang"], (x + c * k, y + sn * k, 0))
            self.s.box(-d["w"] / 2, d["w"] / 2, -T, T, z - 0.05, z + 0.035, sill, d["ang"], (x, y, 0))
            for s in (-1, 1):
                self.s.box(-d["w"] / 2, d["w"] / 2, s * T - 0.03, s * T + 0.03, z, z + 0.045, mark, d["ang"], (x, y, 0))

    def lines(self, area, step, wid, z, m, along="x", off=0.0, h=0.012):
        """strips across a floor, cut to its shape"""
        for g in geoms(area):
            x0, y0, x1, y1 = g.bounds
            k0, k1 = (x0, x1) if along == "y" else (y0, y1)
            k = math.ceil((k0 - off) / step) * step + off
            S = []
            while k < k1:
                S.append(sbox(k - wid / 2, y0, k + wid / 2, y1) if along == "y" else sbox(x0, k - wid / 2, x1, k + wid / 2))
                k += step
            if S:
                self.s.poly(unary_union(S).intersection(g), z - 0.004, z + h, m)

    def tiles(self, area, step, z, ms, seam=0.03):
        """floor plates, each its own faint tone"""
        for g in geoms(area):
            x0, y0, x1, y1 = g.bounds
            i = math.floor(x0 / step)
            while i * step < x1:
                j = math.floor(y0 / step)
                while j * step < y1:
                    q = sbox(i * step + seam / 2, j * step + seam / 2, (i + 1) * step - seam / 2, (j + 1) * step - seam / 2).intersection(g)
                    if not q.is_empty:
                        self.s.poly(q, z - 0.02, z, self.rng.choice(ms))
                    j += 1
                i += 1

    def free(self, r=0.22):
        """where a body of radius r can stand: rooms and doorways less walls and furniture"""
        a = unary_union([p.buffer(-self.half, join_style=2) for _, p in self.rooms.values()] + [d["gap"].buffer(-0.02) for d in self.doors])
        a = a.difference(self.open)
        if self.blocks:
            a = a.difference(unary_union(self.blocks))
        thin = unary_union([p for k, p in self.rooms.values() if k == "svc"])       # in the passages he turns his shoulders
        return a.buffer(-r).union(a.buffer(-r + 0.07).intersection(thin))


def raster(polys, x0, y0, w, h, res):
    """[(polygon, value)] -> picture, y down = her right side (the game's z)"""
    from PIL import Image, ImageDraw
    K = 4
    im = Image.new("L", (w * K, h * K), 0)
    d = ImageDraw.Draw(im)
    f = lambda c: [((x - x0) / res * K, (-y - y0) / res * K) for x, y in c]  # noqa: E731
    for p, v in polys:
        for g in geoms(p):
            d.polygon(f(g.exterior.coords), fill=v)
            for i in g.interiors:
                d.polygon(f(i.coords), fill=0)
    return np.array(im)[K // 2::K, K // 2::K]
