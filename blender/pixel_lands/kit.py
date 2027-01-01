"""The parts every land's plants and rocks are made of (12-31, Grigor: "Just bring it to the same level of detail of
vegetation and all of it"). Shapes: tube, branches, ball, lump, crown, rock, column, leaf, frond, blades. Paint: paint()
gives a colour its mottling, beds, moss or lichen, and dark creases. A new land's piece = a few calls of these
(lands.py), so other planets can reuse the lot."""
import math
import os
import random
import sys

import bpy
import bmesh  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Matrix, Vector, noise

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "pixel_critters"))
import critters as C  # noqa: E402

V = Vector


# ------------------------------------------------------------------ layers: what comes to lie on things
def snow_on(obs, m, thick=0.25, seed=0, lo=0.25, hi=0.75, lumps=1.1):
    """a layer of snow (or sand, ash, moss) lying on whatever looks up: takes the shape of what is under it, thins out to
    nothing at its edge. Works on any mesh; thick in metres; lo..hi = how level a spot must be to hold it"""
    out = []
    for ob in obs if isinstance(obs, (list, tuple)) else [obs]:
        bm = bmesh.new()
        bm.from_mesh(ob.data)
        bm.transform(ob.matrix_world)
        for e in bm.edges:
            e.smooth = True
        big = max((e.calc_length() for e in bm.edges), default=0)
        for _ in range(4):
            long_ = [e for e in bm.edges if e.calc_length() > 0.13 and sum(f.normal.z for f in e.link_faces) > 0.3]
            if big < 0.13 or not long_ or len(bm.verts) > 50000:
                break
            bmesh.ops.subdivide_edges(bm, edges=long_, cuts=1, use_grid_fill=True)
        bmesh.ops.triangulate(bm, faces=bm.faces)
        bm.normal_update()
        off = V((seed * 2.7 % 40, seed * 5.1 % 40, 0))
        k = {}
        for v in bm.verts:
            n = noise.noise(v.co * 1.6 * lumps + off) * 0.30 + noise.noise(v.co * 5.0 * lumps + off) * 0.12
            x = (v.normal.z + n - lo) / (hi - lo)
            k[v] = max(0.0, min(1.0, x))
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if max(k[v] for v in f.verts) <= 0.0], context="FACES")
        for v in bm.verts:
            q = k[v]
            q = q * q * (3 - 2 * q)
            v.co += (V((0, 0, 1)) * 0.75 + v.normal * 0.35) * thick * (q * (1.0 + 0.5 * noise.noise(v.co * 0.9 * lumps + off)) - 0.06)
        for _ in range(2):
            bmesh.ops.smooth_vert(bm, verts=[v for v in bm.verts if k.get(v, 0) > 0.5], factor=0.5, use_axis_x=False, use_axis_y=False, use_axis_z=True)
        out.append(link("layer", bm, m))
    return out


# ------------------------------------------------------------------ paint
def paint(name, rgb, belly=None, back=None, grad=None, mottle=0.16, scale=2.2, ao=0.55, ao_m=0.6, beds=None, top=None, spots=None, stretch=(1, 1, 1)):
    """C.mat's colour with a painter's hand on it. mottle: light and dark patches (share), `scale` per metre.
    beds = (period m, [colours], wobble): layers of rock. top = (rgb, share): what lies on upward faces (moss, sand, salt).
    spots = (rgb, scale, share): lichen, rust, flowers. ao: how dark the creases go, felt over ao_m metres."""
    m = C.mat(name, rgb, belly=belly, back=back, grad=grad)
    nt = m.node_tree
    N, L = nt.nodes.new, nt.links.new
    e_col = nt.nodes["Emission"]
    out = [k.from_socket for k in nt.links if k.to_node == e_col and k.to_socket.name == "Color"][0]
    geo = N("ShaderNodeNewGeometry")
    seed = (sum(ord(c) for c in name) % 97) * 1.37

    def nz(sc, st=(1, 1, 1), off=0.0, det=2.0):
        mp = N("ShaderNodeMapping")
        mp.inputs["Scale"].default_value = st
        mp.inputs["Location"].default_value = (seed + off, seed * 0.7 + off, seed * 0.3)
        L(geo.outputs["Position"], mp.inputs["Vector"])
        n = N("ShaderNodeTexNoise")
        n.inputs["Scale"].default_value = sc
        n.inputs["Detail"].default_value = det
        L(mp.outputs[0], n.inputs["Vector"])
        return n.outputs[0]

    def rng(v, lo, hi, a=0.0, b=1.0):
        r = N("ShaderNodeMapRange")
        for k, x in (("From Min", lo), ("From Max", hi), ("To Min", a), ("To Max", b)):
            r.inputs[k].default_value = x
        L(v, r.inputs["Value"])
        return r.outputs[0]

    def op(kind, a, b):
        q = N("ShaderNodeMath")
        q.operation = kind
        L(a, q.inputs[0])
        if isinstance(b, (int, float)):
            q.inputs[1].default_value = b
        else:
            L(b, q.inputs[1])
        return q.outputs[0]

    def mix(a, b, f, kind="MIX"):
        q = N("ShaderNodeMix")
        q.data_type = "RGBA"
        q.blend_type = kind
        if isinstance(f, (int, float)):
            q.inputs["Factor"].default_value = f
        else:
            L(f, q.inputs["Factor"])
        L(a, q.inputs["A"])
        if isinstance(b, tuple):
            q.inputs["B"].default_value = list(C.srgb_to_lin(b)) + [1.0]
        else:
            L(b, q.inputs["B"])
        return q.outputs["Result"]
    sep = N("ShaderNodeSeparateXYZ")
    L(geo.outputs["Normal"], sep.inputs[0])
    if beds:
        per, cols, wob = beds[:3]
        z = N("ShaderNodeSeparateXYZ")
        L(geo.outputs["Position"], z.inputs[0])
        h = op("ADD", op("DIVIDE", z.outputs["Z"], float(per)), op("MULTIPLY", nz(0.5, off=9.0), float(wob)))
        cr = N("ShaderNodeValToRGB")
        cr.color_ramp.interpolation = "CONSTANT"
        el = cr.color_ramp.elements
        while len(el) < len(cols):
            el.new(0.5)
        r2 = random.Random(int(seed * 100))
        cuts = sorted([0.0] + [(i + r2.uniform(-0.25, 0.25)) / len(cols) for i in range(1, len(cols))])
        if len(beds) > 3:                             # (a fourth entry says where each bed begins, as shares of the period)
            cuts = beds[3]
        for i, c in enumerate(cols):
            el[i].position = cuts[i]
            el[i].color = list(C.srgb_to_lin(c)) + [1.0]
        L(op("FRACT", h, 0.0), cr.inputs[0])
        out = mix(out, cr.outputs[0], 0.85)
    dk = tuple(c * (1.0 - mottle * 1.6) for c in rgb)
    lt = tuple(min(c * (1.0 + mottle * 1.3) + 0.01, 1.0) for c in rgb)
    n1 = nz(scale, stretch)
    if mottle > 0:
        if beds:
            g = N("ShaderNodeRGB")
            out = mix(out, mix(out, (0.35, 0.25, 0.22), 0.55), op("MULTIPLY", rng(n1, 0.52, 0.62), mottle * 2.2))
            nt.nodes.remove(g)
        else:
            out = mix(out, dk, op("MULTIPLY", rng(n1, 0.52, 0.62), 0.7))
            out = mix(out, lt, op("MULTIPLY", rng(nz(scale * 1.7, stretch, 4.0), 0.54, 0.64), 0.7))
    if spots:
        out = mix(out, spots[0], op("MULTIPLY", rng(nz(spots[1], off=21.0, det=1.0), 0.72 - 0.3 * spots[2], 0.75 - 0.3 * spots[2]), 0.9))
    if top:
        up = rng(sep.outputs["Z"], 0.35, 0.75)
        out = mix(out, top[0], op("MULTIPLY", rng(op("ADD", op("MULTIPLY", up, 0.6), op("MULTIPLY", nz(scale * 1.3, off=33.0), 0.55)), 0.86 - 0.4 * top[1], 0.94 - 0.4 * top[1]), 0.92))
    if ao > 0:
        a = N("ShaderNodeAmbientOcclusion")
        a.inputs["Distance"].default_value = ao_m
        a.samples = 6
        out = mix(mix(out, (0.10, 0.09, 0.14), ao), out, rng(a.outputs["AO"], 0.15, 0.85))
    L(out, e_col.inputs["Color"])
    return m


# ------------------------------------------------------------------ shapes (all plain bmesh: quick)
def link(name, bm, mats, smooth=True):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    for m in mats if isinstance(mats, (list, tuple)) else [mats]:
        me.materials.append(m)
    for p in me.polygons:
        p.use_smooth = smooth
    return ob


def tube(pts, radii, m, segs=8, wob=0.0, seed=0, flare=None):
    """a limb along points; flare = (n ribs, how far, height): buttress roots at its foot"""
    bm = bmesh.new()
    pts = [V(p) for p in pts]
    prev = None
    for k, p in enumerate(pts):
        d = (pts[min(k + 1, len(pts) - 1)] - pts[max(k - 1, 0)]).normalized()
        x = d.cross(V((0.3, 1, 0.1))).normalized()
        y = d.cross(x).normalized()
        row = []
        for i in range(segs):
            a = math.tau * i / segs
            r = radii[k] * (1.0 + wob * noise.noise(V((math.cos(a) * 1.7 + seed, math.sin(a) * 1.7, p.z * 0.9 + seed))))
            if flare:
                n, far, fh = flare
                t = max(0.0, 1.0 - p.z / fh)
                r += far * t * t * max(0.0, math.cos(a * n + seed)) ** 2
            row.append(bm.verts.new(p + x * math.cos(a) * r + y * math.sin(a) * r))
        if prev:
            for i in range(segs):
                bm.faces.new((prev[i], prev[(i + 1) % segs], row[(i + 1) % segs], row[i]))
        prev = row
    c = bm.verts.new(pts[-1])
    for i in range(segs):
        bm.faces.new((prev[i], prev[(i + 1) % segs], c))
    return link("tube", bm, m)


def branches(rng, base, d, length, r, depth, m, spread=0.7, up=0.25, kids=3, crook=0.25, segs=7, tips=None, min_r=0.02):
    """a crooked limb that forks; returns the ends (point, direction, length of the last bit)"""
    tips = tips if tips is not None else []
    pts = [V(base)]
    d = V(d).normalized()
    n = 5
    for i in range(n):
        d = (d + V((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-0.6, 0.6))) * crook + V((0, 0, up * 0.25))).normalized()
        pts.append(pts[-1] + d * length / n)
    r1 = max(r * 0.62, min_r)
    tube(pts, [r + (r1 - r) * i / n for i in range(n + 1)], m, segs)
    if depth <= 0:
        tips.append((pts[-1], d, length))
        return tips
    ph = rng.uniform(0, math.tau)
    for k in range(kids):
        a = ph + math.tau * k / kids + rng.uniform(-0.5, 0.5)
        side = V((math.cos(a), math.sin(a), 0.0))
        nd = (d * (1.0 - spread * 0.5) + side * spread + V((0, 0, up))).normalized()
        at = pts[-1] if k < 2 else pts[-2]
        branches(rng, at, nd, length * rng.uniform(0.6, 0.85), r1 * rng.uniform(0.7, 0.9), depth - 1, m, spread, up, kids, crook, max(segs - 1, 5), tips, min_r)
    return tips


def ball(c, size, m, sub=2, rot=None, smooth=True):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=0.5)
    mx = Matrix.Translation(V(c)) @ (rot.to_matrix().to_4x4() if rot else Matrix()) @ Matrix.Diagonal(V((size[0], size[1], size[2], 1)))
    bm.transform(mx)
    return link("ball", bm, m, smooth)


def lump(c, size, m, seed, rough=0.28, freq=1.4, sub=3, fine=0.10, low=None):
    """a mass of leaves: an ellipsoid pushed in and out by noise, so its edge breaks into lobes. low: cut flat under this"""
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=0.5)
    off = V((seed * 7.31, seed * 3.17, seed * 5.53))
    for v in bm.verts:
        d = v.co.normalized()
        n = noise.noise(d * freq * 2.0 + off) * 0.7 + noise.noise(d * freq * 4.4 + off * 1.7) * 0.3
        k = 1.0 + rough * n + fine * noise.noise(d * 9.0 + off * 2.3)
        v.co = V((d.x * size[0] * k, d.y * size[1] * k, d.z * size[2] * k)) * 0.5
        if low is not None and v.co.z < low * size[2]:
            v.co.z = low * size[2] + (v.co.z - low * size[2]) * 0.25
        v.co += V(c)
    return link("lump", bm, m)


FINE = os.environ.get("FINE", "") == "1"      # drawn three times finer: then the paint has single leaves and grit in it


def grain(m, leaf):
    """what only shows close up: leaves about a hand long on a crown, grit and hairline cracks on all else"""
    if not FINE or m.get("grain"):
        return
    m["grain"] = True
    nt = m.node_tree
    N, L = nt.nodes.new, nt.links.new
    e = nt.nodes["Emission"]
    was = [k.from_socket for k in nt.links if k.to_node == e and k.to_socket.name == "Color"][0]
    geo = N("ShaderNodeNewGeometry")
    if leaf:
        v = N("ShaderNodeTexVoronoi")
        v.inputs["Scale"].default_value = 6.5
        mp = N("ShaderNodeMapping")
        mp.inputs["Scale"].default_value = (1.0, 1.0, 1.7)         # (leaves hang: flatter than wide)
        L(geo.outputs["Position"], mp.inputs["Vector"])
        L(mp.outputs[0], v.inputs["Vector"])
        s = N("ShaderNodeSeparateColor")
        L(v.outputs["Color"], s.inputs[0])
        a, lo, hi, d = s.outputs[0], 0.64, 1.40, v.outputs["Distance"]
    else:
        n = N("ShaderNodeTexNoise")
        n.inputs["Scale"].default_value = 11.0
        n.inputs["Detail"].default_value = 5.0
        n.inputs["Roughness"].default_value = 0.7
        L(geo.outputs["Position"], n.inputs["Vector"])
        a, lo, hi, d = n.outputs[0], 0.62, 1.38, None
    r = N("ShaderNodeMapRange")
    for k, x in (("To Min", lo), ("To Max", hi)):
        r.inputs[k].default_value = x
    L(a, r.inputs["Value"])
    f = r.outputs[0]
    if d is not None:
        g = N("ShaderNodeMapRange")                                # the gaps between leaves
        for k, x in (("From Min", 0.42), ("From Max", 0.70), ("To Min", 1.0), ("To Max", 0.38)):
            g.inputs[k].default_value = x
        L(d, g.inputs["Value"])
        q = N("ShaderNodeMath")
        q.operation = "MULTIPLY"
        L(f, q.inputs[0])
        L(g.outputs[0], q.inputs[1])
        f = q.outputs[0]
    mx = N("ShaderNodeVectorMath")
    mx.operation = "SCALE"
    L(was, mx.inputs[0])
    L(f, mx.inputs["Scale"])
    L(mx.outputs[0], e.inputs["Color"])


def leaves(P, N, k, mats, size, seed, slim=0.5, hang=0.35):
    """single leaves, each a small kite of its own tilt and green. P, N: where and which way out; k: which green (a share of
    the list, 0 dark .. 1 pale); size: how long (m). Any shape can wear them"""
    n = len(P)
    if n == 0:
        return
    q = np.random.default_rng(seed)
    P, N, k = np.asarray(P, float), np.asarray(N, float), np.asarray(k, float)
    L = size * q.uniform(0.7, 1.3, n)
    t = N + q.normal(0, 0.55, (n, 3))
    t /= np.linalg.norm(t, axis=1)[:, None] + 1e-9
    a = np.cross(t, q.normal(0, 1, (n, 3)))
    a[:, 2] -= hang                                           # (they hang a little)
    a /= np.linalg.norm(a, axis=1)[:, None] + 1e-9
    b = np.cross(t, a)
    return kites(np.stack([P - a * L[:, None] * 0.5, P + b * L[:, None] * slim * 0.5, P + a * L[:, None] * 0.5, P - b * L[:, None] * slim * 0.5], 1), k, mats)


def strands(P, D, N, L, W, k, mats):
    """narrow kites laid along D (needles, twigs, straw): P their root, N their face, L long and W wide (m), k which green"""
    P, D, N = np.asarray(P, float), np.asarray(D, float), np.asarray(N, float)
    n = len(P)
    D = D / (np.linalg.norm(D, axis=1)[:, None] + 1e-9)
    b = np.cross(N, D)
    b /= np.linalg.norm(b, axis=1)[:, None] + 1e-9
    L, W = np.asarray(L, float)[:, None], np.asarray(W, float)[:, None]
    return kites(np.stack([P, P + D * L * 0.45 + b * W * 0.5, P + D * L, P + D * L * 0.45 - b * W * 0.5], 1), k, mats)


def bough(rng, base, out, length, width, rise, droop, mats, acc, needle=0.30, pitch=0.13, light=0.0):
    """a conifer's branch: a rib that climbs and droops, twigs both sides, needles on every twig. acc collects them (a dict of
    lists: hand it to needles() once for the whole tree)"""
    out = V(out).normalized()
    side = V((-out.y, out.x, 0))
    p = V(base)
    n = max(4, int(length / pitch))
    for k in range(n + 1):
        t = k / n
        ang = rise - droop * t
        f = out * math.cos(ang) + V((0, 0, math.sin(ang)))
        up = V((0, 0, 1)) * math.cos(ang) - out * math.sin(ang)
        p = p + f * (length / n)
        w = width * 0.5 * min(1.0, 0.35 + t * 2.2) * (1.0 - t) ** 0.55 + 0.10
        for u in (-1, 0, 1):                                   # the rib itself wears needles too
            acc["P"].append(p - f * needle * 0.5)
            acc["D"].append((f + side * u * 0.5 + V((0, 0, 0.1))).normalized())
            acc["N"].append(up)
            acc["L"].append(needle)
            acc["k"].append(0.14 + 0.62 * t + light)
        for s in (-1, 1):
            d = (f * rng.uniform(0.45, 0.8) + side * s + V((0, 0, rng.uniform(-0.55, -0.2)))).normalized()
            m = max(1, int(w / (needle * 0.42)))
            for j in range(m):
                q = (j + 0.5) / m
                o = p + d * w * q + V((0, 0, -0.10 * w * q * q))
                for u in (-1, 1):
                    e = (d + side.cross(d) * 0.0 + (f * 0.8 if u > 0 else V((0, 0, -0.55))) * rng.uniform(0.5, 1.0) + V((rng.uniform(-.2, .2), rng.uniform(-.2, .2), rng.uniform(-.2, .1)))).normalized()
                    acc["P"].append(o)
                    acc["D"].append(e)
                    acc["N"].append(up + V((rng.uniform(-.3, .3), rng.uniform(-.3, .3), 0)))
                    acc["L"].append(needle * rng.uniform(0.75, 1.25))
                    acc["k"].append(0.02 + 0.46 * t + 0.46 * q * (0.5 + 0.5 * t) + light + rng.uniform(-0.12, 0.12) - (0.16 if u < 0 else 0.0))


def needles(acc, mats, slim=0.30):
    if acc["P"]:
        L = np.array(acc["L"])
        strands(acc["P"], acc["D"], acc["N"], L, L * slim, np.clip(acc["k"], 0, 0.999), mats)


def conifer(rng, H, z0, R0, mats, core, step=1.25, rise=0.05, droop=0.8, needle=0.34):
    """a spruce or fir: boughs in whorls, each whorl's tips over the next one's backs, dark inside"""
    tube([(0, 0, z0 + 0.2), (0, 0, H * 0.5), (0, 0, H * 0.72), (0, 0, H - 1.5)], [R0 * 0.42, R0 * 0.22, R0 * 0.09, 0.03], core, 12, 0.2, 1)
    acc = {c: [] for c in "PDNLk"}
    z, w = z0 + 0.3, 0
    while z < H - 0.25:
        t = (z - z0) / (H - z0)
        R = R0 * (1 - t) ** 0.85 + 0.10
        n = max(4, int(9 * (1 - t) + 4))
        ph = rng.uniform(0, math.tau)
        for i in range(n):
            a = ph + math.tau * i / n + rng.uniform(-0.22, 0.22)
            Lh = R * rng.uniform(0.80, 1.12)
            bough(rng, (0, 0, z + rng.uniform(-0.2, 0.2)), (math.cos(a), math.sin(a), 0), Lh, max(0.34, Lh * 0.62), rise + 0.5 * t, droop * (1 - 0.5 * t), mats, acc, needle * (0.7 + 0.3 * (1 - t)), light=rng.uniform(-0.06, 0.10))
        z += step * (0.62 + 0.38 * (1 - t))
        w += 1
    for k in range(26):                                        # the leader, standing straight up
        a = k * 2.4
        acc["P"].append(V((0, 0, H - 1.5 + k * 0.05)))
        acc["D"].append(V((math.cos(a) * 0.5, math.sin(a) * 0.5, 0.9)))
        acc["N"].append(V((math.sin(a), -math.cos(a), 0.2)))
        acc["L"].append(0.32)
        acc["k"].append(0.5 + 0.1 * (k % 4))
    needles(acc, mats)


def kites(Q, k, mats):
    """many four-cornered leaves (n x 4 corners) in one mesh, each with the paint its k picks"""
    n = len(Q)
    me = bpy.data.meshes.new("leaves")
    me.vertices.add(n * 4)
    me.vertices.foreach_set("co", Q.reshape(-1).astype(np.float32))
    me.loops.add(n * 4)
    me.loops.foreach_set("vertex_index", np.arange(n * 4, dtype=np.int32))
    me.polygons.add(n)
    me.polygons.foreach_set("loop_start", np.arange(0, n * 4, 4, dtype=np.int32))
    for m in mats:
        me.materials.append(m)
    me.polygons.foreach_set("material_index", np.clip(np.asarray(k) * len(mats), 0, len(mats) - 1).astype(np.int32))
    me.update(calc_edges=True)
    ob = bpy.data.objects.new("leaves", me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def shades(mats):
    """the crown's own greens with a darker and a paler step of each between them, for single leaves"""
    out = []
    for m in mats:
        for f in (0.74, 1.0, 1.28):
            nm = "%s_%d" % (m.name, round(f * 100))
            g = bpy.data.materials.get(nm)
            if g is None:
                g = m.copy()
                g.name = nm
                nt = g.node_tree
                e = nt.nodes["Emission"]
                was = [k.from_socket for k in nt.links if k.to_node == e and k.to_socket.name == "Color"][0]
                mx = nt.nodes.new("ShaderNodeVectorMath")
                mx.operation = "SCALE"
                nt.links.new(was, mx.inputs[0])
                mx.inputs["Scale"].default_value = f
                nt.links.new(mx.outputs[0], e.inputs["Color"])
                g["grain"] = True
                C.MATS.append(g)
            out.append(g)
    return out


def crown(c, size, mats, seed, clumps=46, clump=0.16, rough=0.25, low=None, flat=0.7, leaf=None, slim=0.5, hang=0.35):
    """a mass of leaves with sprays standing out of it in all its greens (clump: their size, share of the mass)"""
    own = shades(mats) if FINE else None
    for m in mats:
        grain(m, True)
    LP, LN, LK = [], [], []
    qr = np.random.default_rng(seed * 7 + 3)
    rng = random.Random(seed * 13 + 5)
    lump(c, (size[0] * 0.9, size[1] * 0.9, size[2] * 0.9), mats[0], seed, rough=rough, low=low)
    bms = [bmesh.new() for _ in mats]
    mean = (size[0] + size[1]) * 0.5
    if mean > 1.7:
        # a big crown is made of many small sprays, not of a few big ones: about 0.6 m each
        sp = 0.30 + 0.05 * mean
        clump = sp / mean
        clumps = int(min(700, 4.6 * mean * mean / (sp * sp) * (0.5 + 0.5 * size[2] / mean)))
    for i in range(clumps):
        z = rng.uniform(-0.55, 1.0)
        a = rng.uniform(0, math.tau)
        q = math.sqrt(max(0.0, 1.0 - z * z))
        d = V((math.cos(a) * q, math.sin(a) * q, z))
        if low is not None and d.z * 0.5 < low:
            continue
        p = V(c) + V((d.x * size[0], d.y * size[1], d.z * size[2])) * 0.5 * (rng.uniform(0.86, 1.02) if mean <= 1.7 else rng.choice([0.9, 0.96, 1.0, 1.04, 1.1, 1.17]))
        s = mean * clump * rng.uniform(0.7, 1.35)
        # a spray lies flat across the light: its paler paint on top of the mass
        patch = noise.noise(p * (0.9 if mean > 1.7 else 0.0) + V((seed * 1.7, 0, 0))) * 0.55
        k = min(len(mats) - 1, int((0.32 + 0.48 * z + patch + rng.uniform(-0.22, 0.22)) * len(mats))) if len(mats) > 1 else 0
        bm = bms[max(k, 0)]
        g = bmesh.ops.create_icosphere(bm, subdivisions=1, radius=0.5)
        off = V((rng.uniform(0, 90), rng.uniform(0, 90), 0))
        rot = d.to_track_quat("Z", "Y").to_matrix().to_4x4()
        for v in g["verts"]:
            e = v.co.normalized()
            v.co = v.co * (1.0 + 0.5 * noise.noise(e * 2.4 + off))
            v.co = p + rot @ V((v.co.x * s * 1.25, v.co.y * s * 1.25, v.co.z * s * flat))
        if FINE:
            # the spray itself: some tens of leaves standing off a darker middle
            lf = leaf or (0.17 if mean > 1.7 else 0.10)
            cnt = int(min(140, max(14, 2.3 * s * s / (lf * lf * slim))))
            e = qr.normal(0, 1, (cnt, 3))
            e[:, 2] = np.abs(e[:, 2]) * 0.9 - 0.25
            e /= np.linalg.norm(e, axis=1)[:, None]
            R3 = np.array(rot.to_3x3())
            w = e * np.array([s * 0.66, s * 0.66, s * flat * 0.60]) * qr.uniform(0.85, 1.12, cnt)[:, None]
            LP.append(w @ R3.T + np.array(p))
            LN.append((e * np.array([1, 1, 1.4])) @ R3.T)
            LK.append((max(k, 0) + 0.5 + 0.55 * e[:, 2] + qr.normal(0, 0.24, cnt)) / len(mats))
            bmesh.ops.scale(bm, vec=(0.9, 0.9, 0.9), verts=g["verts"], space=Matrix.Translation(-p))
    for bm, m in zip(bms, mats):
        link("sprays", bm, (own[mats.index(m) * 3] if FINE else m))
    if FINE and LP:
        leaves(np.concatenate(LP), np.concatenate(LN), np.clip(np.concatenate(LK), 0, 0.999), own, leaf or (0.17 if mean > 1.7 else 0.10), seed, slim, hang)


def broken(bm, seed, big, bed=0.0, deep=1.0, ledge=0.36):
    """a smooth stone's skin seen close: flat breaks, a few cracks that run deep, ledges where its beds lie (bed: their height, m)"""
    step = max(0.035, big / 90)
    for _ in range(5):
        long_ = [e for e in bm.edges if e.calc_length() > step * 1.6]
        if not long_ or len(bm.verts) > 60000:
            break
        bmesh.ops.subdivide_edges(bm, edges=long_, cuts=1, use_grid_fill=True)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    bm.normal_update()
    off = V((seed * 3.1 % 50, seed * 7.7 % 50, seed * 1.3 % 50))
    amp = min(0.17, 0.045 + big * 0.02) * deep
    f = 1.0 / max(min(big, 4.0) * 0.30, 0.22)
    new = []
    for v in bm.verts:
        p = v.co
        w = p + V((noise.noise(p * f * 2 + off), noise.noise(p * f * 2 + off * 1.7), noise.noise(p * f * 2 + off * 2.3))) * (0.22 / f)
        d, pts = noise.voronoi(w * f + off)
        cell = pts[0]
        # each piece between the cracks is a face of its own: tilted, a little in or out
        h = noise.cell(cell * 3.7 + off)
        tilt = V((noise.cell(cell * 1.3 + off), noise.cell(cell * 2.1 + off), noise.cell(cell * 2.9 + off)))
        gap = d[1] - d[0]
        crack = max(0.0, 1.0 - gap * 9.0) * (1.0 if noise.noise(p * f * 0.6 + off * 2) > -0.05 else 0.15)
        o = amp * (0.55 * h + 0.9 * tilt.dot((w * f + off) - cell)) - amp * 0.75 * crack
        if bed > 0:
            z = (p.z + noise.noise(p * 0.5 + off) * bed * 0.7) / bed
            o += amp * ledge * (z - math.floor(z) - 0.5)
        o += noise.fractal(p * 6.0 + off, 1.0, 2.1, 3) * amp * 0.20
        new.append(p + v.normal * o)
    for v, p in zip(bm.verts, new):
        v.co = p
    bm.normal_update()


def rock(c, size, m, seed, cuts=9, rough=0.16, freq=1.3, sub=4, flat=True, turn=0.0, sit=0.25, fine=0.03):
    """a boulder: a rough ball with planes knocked off it, sunk a little into the ground"""
    rng = random.Random(seed)
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=0.5)
    off = V((seed * 3.3, seed * 1.9, seed * 5.1))
    planes = []
    for i in range(cuts):
        n = V((rng.gauss(0, 1), rng.gauss(0, 1), rng.gauss(0.15, 0.8))).normalized()
        planes.append((n, rng.uniform(0.33, 0.44)))
    ct, st = math.cos(turn), math.sin(turn)
    for v in bm.verts:
        d = v.co.normalized()
        p = v.co * (1.0 + rough * 2.0 * noise.noise(d * freq + off))
        for n, k in planes:
            e = p.dot(n) - k
            if e > 0:
                p -= n * e * 0.92
        p *= 1.0 + fine * noise.noise(d * 7.0 + off)
        x, y, z = p.x * size[0], p.y * size[1], (p.z + 0.5 - sit) * size[2]
        v.co = V((x * ct - y * st, x * st + y * ct, z)) + V(c)
    if FINE and max(size) > 0.25:
        broken(bm, seed, max(size), max(0.2, size[2] * 0.30) if max(size) > 1.0 else 0.0, ledge=0.2)
        ob = link("rock", bm, m)
        ob.data.set_sharp_from_angle(angle=math.radians(26))
        return ob
    return link("rock", bm, m)


def spire(c, h, r0, r1, m, seed, beds=0.0, segs=18, rings=40, lean=(0, 0), rough=0.35, waist=None):
    """a standing rock, worn to a point: beds > 0 = hard and soft layers that stick out and fall back; waist = (height share, share)"""
    bm = bmesh.new()
    rng = random.Random(seed)
    prev = None
    off = V((seed * 2.1, seed * 4.7, 0))
    lay = [rng.uniform(-1, 1) for _ in range(64)]
    for k in range(rings + 1):
        t = k / rings
        z = h * t
        R = r0 + (r1 - r0) * t ** 0.8
        if waist:
            R *= 1.0 - waist[1] * math.exp(-((t - waist[0]) / 0.16) ** 2)
        if beds > 0:
            R *= 1.0 + beds * lay[int(z / 0.55) % 64]
        if t > 0.9:
            R *= math.sqrt(max(0.02, 1.0 - ((t - 0.9) / 0.1) ** 2))
        row = []
        for i in range(segs):
            a = math.tau * i / segs
            q = R * (1.0 + rough * noise.noise(V((math.cos(a) * 1.3, math.sin(a) * 1.3, z * 0.35)) + off) + 0.10 * noise.noise(V((math.cos(a) * 4.0, math.sin(a) * 4.0, z * 1.6)) + off))
            row.append(bm.verts.new(V((c[0] + lean[0] * z + math.cos(a) * q, c[1] + lean[1] * z + math.sin(a) * q, c[2] - 0.15 + z))))
        if prev:
            for i in range(segs):
                bm.faces.new((prev[i], prev[(i + 1) % segs], row[(i + 1) % segs], row[i]))
        prev = row
    bm.faces.new(prev)
    if FINE:
        broken(bm, seed, max(r0, r1) * 2.0, 0.55 if beds > 0 else 0.0, 1.1)
        ob = link("spire", bm, m)
        ob.data.set_sharp_from_angle(angle=math.radians(26))
        return ob
    return link("spire", bm, m)


def column(c, r, h, m, seed, tilt=(0, 0), sides=6):
    """a basalt column: six sides, a broken top"""
    rng = random.Random(seed)
    bm = bmesh.new()
    ph = 0.26
    lo = [bm.verts.new(V((c[0] + math.cos(math.tau * i / sides + ph) * r, c[1] + math.sin(math.tau * i / sides + ph) * r, -0.2))) for i in range(sides)]
    s = (rng.uniform(-0.14, 0.14), rng.uniform(-0.14, 0.14))
    hi = []
    for v in lo:
        x, y = v.co.x, v.co.y
        hi.append(bm.verts.new(V((x + tilt[0] * h, y + tilt[1] * h, h + (x - c[0]) * s[0] + (y - c[1]) * s[1]))))
    for i in range(sides):
        bm.faces.new((lo[i], lo[(i + 1) % sides], hi[(i + 1) % sides], hi[i]))
    bm.faces.new(hi)
    bmesh.ops.bevel(bm, geom=[e for e in bm.edges if e.verts[0] in hi and e.verts[1] in hi], offset=r * 0.10, segments=1)
    return link("col", bm, m, smooth=False)


def cube(c, s, m, rot=(0, 0, 0)):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    from mathutils import Euler
    bm.transform(Matrix.Translation(V(c)) @ Euler(rot).to_matrix().to_4x4() @ Matrix.Diagonal(V((s[0], s[1], s[2], 1))))
    return link("cube", bm, m, smooth=False)


class Leaves:
    """many leaves in one mesh"""
    def __init__(self):
        self.bm = bmesh.new()

    def blade(self, base, out, length, width, droop, rise, segs=6, fold=0.0, tip=0.8, torn=0.0, rng=None, belly=0.45):
        """one leaf: leaves base towards `out` (flat direction), climbs by rise (rad), its end drooping"""
        out = V(out).normalized()
        side = V((-out.y, out.x, 0))
        p = V(base)
        prev = None
        for k in range(segs + 1):
            t = k / segs
            ang = rise - droop * t * t * 1.6
            if k:
                p = p + (out * math.cos(ang) + V((0, 0, math.sin(ang)))) * (length / segs)
            w = width * 0.5 * (math.sin(math.pi * min(1.0, (t * (1 - belly * 0.5) + belly * 0.5 * t ** 0.5) * 0.93 + 0.07)) ** tip)
            if torn and rng and 0 < k < segs:
                w *= rng.uniform(1.0 - torn, 1.0)
            n = V((0, 0, 1)) * math.cos(ang) - out * math.sin(ang)
            a = self.bm.verts.new(p - side * w + n * fold * w)
            b = self.bm.verts.new(p)
            c = self.bm.verts.new(p + side * w + n * fold * w)
            if prev:
                self.bm.faces.new((prev[0], prev[1], b, a))
                self.bm.faces.new((prev[1], prev[2], c, b))
            prev = (a, b, c)

    def frond(self, base, out, length, width, droop, rise, pairs=18, hang=0.35, segs=10):
        """a palm's or fern's leaf: a rib with leaflets both sides"""
        out = V(out).normalized()
        side = V((-out.y, out.x, 0))
        p = V(base)
        pts = [p.copy()]
        angs = [rise]
        for k in range(1, pairs + 1):
            t = k / pairs
            ang = rise - droop * t * 1.5
            p = p + (out * math.cos(ang) + V((0, 0, math.sin(ang)))) * (length / pairs)
            pts.append(p.copy())
            angs.append(ang)
        for k in range(1, pairs + 1):
            t = k / pairs
            f = out * math.cos(angs[k]) + V((0, 0, math.sin(angs[k])))
            w = width * 0.5 * math.sin(math.pi * (0.12 + 0.80 * t)) ** 0.7
            lw = length / pairs * 0.62
            for s in (-1, 1):
                d = (side * s + f * 0.55 + V((0, 0, -hang))).normalized()
                a = self.bm.verts.new(pts[k] - f * lw * 0.5)
                b = self.bm.verts.new(pts[k] + f * lw * 0.5)
                c = self.bm.verts.new(pts[k] + d * w)
                self.bm.faces.new((a, b, c))
        for k in range(pairs):
            q = side * 0.035
            vs = [self.bm.verts.new(x) for x in (pts[k] - q, pts[k] + q, pts[k + 1] + q * 0.7, pts[k + 1] - q * 0.7)]
            self.bm.faces.new(vs)

    def done(self, m):
        return link("leaves", self.bm, m, smooth=False)


def tuft(rng, c, n, radius, h, w, lean, m, heads=None, up=0.55):
    """a tussock: n tapered blades arching out. heads = (material, thick, long, share): seed heads"""
    L = Leaves()
    H = Leaves()
    c = V(c)
    for i in range(n):
        a = rng.uniform(0, math.tau)
        r = radius * math.sqrt(rng.random())
        o = V((math.cos(a), math.sin(a), 0))
        k = h * rng.uniform(up, 1.0)
        rise = 1.52 - lean * (0.25 + 0.75 * r / max(radius, 0.01)) * rng.uniform(0.5, 1.1)
        L.blade(c + o * r, o, k, w * rng.uniform(0.8, 1.2), lean * rng.uniform(0.2, 0.8), rise, segs=5, tip=0.6)
        if heads and rng.random() < heads[3]:
            e = c + o * (r + math.cos(rise) * k * 0.95) + V((0, 0, math.sin(rise) * k * 0.94))
            H.blade(e, o, heads[2], heads[1], 0.5, rise, segs=3, tip=0.6)
    L.done(m)
    if heads:
        H.done(heads[0])
    else:
        H.bm.free()
