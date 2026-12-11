# Brask art pass geometry (2026-12-11): inside structure, engines that read as engines, see-through cockpit,
# stencils per livery, and damage that follows its cause. Everything is built in model coordinates (the same
# coordinates a2.body() uses before the lift) and then placed with its host part's transform.
import bpy, bmesh, math, random
from mathutils import Vector, Matrix
import a2, kit, art_look
from kit import box, beam, loft, _obj, mat, prof
from a2 import _cyl, sec_at, loft3

R = random.Random(7)
def M(name, col, rough=0.5, metal=0.0, emit=None, es=0.0): return art_look.simple(name, col, rough, metal, emit, es)

def mats():
    return dict(
        frame=M("frame_al", (0.50, 0.51, 0.50), 0.45, 0.5), primer=M("primer", art_look.PRIMER, 0.8),
        deck=M("deck", (0.16, 0.16, 0.16), 0.7, 0.3), cabin=M("cabin", (0.34, 0.33, 0.31), 0.75),
        heat=M("heatmetal", (0.36, 0.31, 0.30), 0.35, 0.85), shield=M("heatshield", (0.20, 0.18, 0.17), 0.55, 0.6),
        bare=M("baremetal", art_look.BARE, 0.35, 0.8), fan=M("fanmetal", (0.30, 0.31, 0.33), 0.3, 0.9),
        glow=M("nozglow", (0.2, 0.1, 0.05), 0.5, 0.0, (1.0, 0.55, 0.22), 0.0),
        fuel=M("pipe_fuel", (0.55, 0.42, 0.16), 0.35, 0.8), hyd=M("pipe_hyd", (0.20, 0.28, 0.45), 0.4, 0.6),
        cable=M("cable", (0.05, 0.05, 0.05), 0.8), screen=M("screen", (0.02, 0.05, 0.05), 0.3, 0.0, (0.25, 0.85, 0.75), 2.5),
        screen2=M("screen2", (0.05, 0.03, 0.01), 0.3, 0.0, (1.0, 0.6, 0.2), 2.0), seat=M("seatpad", (0.12, 0.11, 0.10), 0.85),
        crate=M("crate", (0.24, 0.30, 0.36), 0.7), crate2=M("crate2", (0.42, 0.36, 0.22), 0.7))

CUTMAT = None
ATTACH = []          # (obj, host name)
def attach(o, host):
    ATTACH.append((o, host)); return o
def place_all():
    bpy.context.view_layer.update()
    for o, h in ATTACH:
        H = bpy.data.objects.get(h)
        if H is not None: o.matrix_world = H.matrix_world @ o.matrix_world
    ATTACH.clear(); bpy.context.view_layer.update()

def pipe(name, pts, r, m):
    cu = bpy.data.curves.new(name, 'CURVE'); cu.dimensions = '3D'; cu.bevel_depth = r; cu.bevel_resolution = 2
    sp = cu.splines.new('POLY'); sp.points.add(len(pts) - 1)
    for p, q in zip(sp.points, pts): p.co = (*q, 1)
    o = bpy.data.objects.new(name, cu); bpy.context.scene.collection.objects.link(o); cu.materials.append(m)
    bpy.context.view_layer.update()
    me = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    mo = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(mo)
    bpy.data.objects.remove(o, do_unlink=True)
    return mo

def bake(o):
    bpy.context.view_layer.update(); dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(o.evaluated_get(dg)); o.modifiers.clear(); o.data = me

# ---------------------------------------------------------------- 2D helpers
def inset(pts, d):
    """offset a closed 2D polygon inward by d (miter)."""
    n = len(pts); cx = sum(p[0] for p in pts) / n; cy = sum(p[1] for p in pts) / n
    nr = []
    for i in range(n):
        a, b = Vector(pts[i]), Vector(pts[(i + 1) % n]); e = b - a
        nn = Vector((-e.y, e.x)).normalized() if e.length > 1e-6 else Vector((0, 0))
        if nn.dot(Vector((cx, cy)) - (a + b) / 2) < 0: nn = -nn
        nr.append(nn)
    out = []
    for i in range(n):
        n0, n1 = nr[i - 1], nr[i]; m = n0 + n1
        k = 1 + n0.dot(n1)
        out.append(tuple(Vector(pts[i]) + m * (d / k if k > 0.2 else d)))
    return out

def width_at(pts, z):
    ys = []
    n = len(pts)
    for i in range(n):
        (y0, z0), (y1, z1) = pts[i], pts[(i + 1) % n]
        if (z0 - z) * (z1 - z) <= 0 and z0 != z1: ys.append(y0 + (y1 - y0) * (z - z0) / (z1 - z0))
    return (min(ys), max(ys)) if ys else (0, 0)

# ---------------------------------------------------------------- hull structure
def hull_sec(x): return prof(*sec_at(x))

def skeleton(P, skip=(), x0=-24.4, x1=13.4, step=1.6, decks=True, cargo=False):
    """ring frames + stringers + deck floors inside the main hull; skip = [(centre, r)] removes pieces (broken)."""
    def gone(p): return any((Vector(p) - Vector(c)).length < r for c, r in skip)
    xs = []; x = x0
    while x <= x1 + 1e-6: xs.append(round(x, 3)); x += step
    bmF = bmesh.new(); bmS = bmesh.new()
    rings = {}
    for x in xs:
        o = inset(hull_sec(x), 0.04); i_ = inset(hull_sec(x), 0.30); rings[x] = inset(hull_sec(x), 0.1)
        n = len(o)
        for k in range(n):
            j = (k + 1) % n
            mid = (x, (o[k][0] + o[j][0]) / 2, (o[k][1] + o[j][1]) / 2)
            if gone(mid): continue
            q = [(o[k], o[j], i_[j], i_[k])]
            vs = []
            for dx in (-0.06, 0.06):
                vs.append([bmF.verts.new((x + dx, *p)) for p in q[0]])
            a, b = vs
            for f in ((a[0], a[1], a[2], a[3]), (b[3], b[2], b[1], b[0]), (a[0], b[0], b[1], a[1]), (a[1], b[1], b[2], a[2]),
                      (a[2], b[2], b[3], a[3]), (a[3], b[3], b[0], a[0])):
                bmF.faces.new(f)
    bmesh.ops.recalc_face_normals(bmF, faces=bmF.faces)
    fr = _obj("ART_frames", bmF, P['frame'])
    # stringers: at every ring point and edge midpoint, between neighbouring frames
    FB = a2._Frames()
    for xa, xb in zip(xs, xs[1:]):
        ra, rb = rings[xa], rings[xb]; n = len(ra)
        for k in range(n):
            j = (k + 1) % n
            for pa, pb in ((ra[k], rb[k]), (((ra[k][0] + ra[j][0]) / 2, (ra[k][1] + ra[j][1]) / 2), ((rb[k][0] + rb[j][0]) / 2, (rb[k][1] + rb[j][1]) / 2))):
                p1, p2 = (xa, *pa), (xb, *pb)
                if gone(((xa + xb) / 2, (pa[0] + pb[0]) / 2, (pa[1] + pb[1]) / 2)): continue
                FB.bar(p1, p2, 0.09)
    st = FB.done("ART_stringers", P['frame'])
    out = [fr, st]
    if decks:
        for zd, xa_, xb_ in ((2.4, -22.0, 13.4), (5.4, -12.0, 13.4)):
            bm = bmesh.new()
            for xa, xb in zip(xs, xs[1:]):
                if xb <= xa_ or xa >= xb_: continue
                ya = width_at(inset(hull_sec(xa), 0.3), zd); yb = width_at(inset(hull_sec(xb), 0.3), zd)
                lo, hi = max(ya[0], yb[0]), min(ya[1], yb[1])
                if hi - lo < 0.5: continue
                c = ((xa + xb) / 2, (lo + hi) / 2, zd - 0.06)
                if gone(c): continue
                r = bmesh.ops.create_cube(bm, size=1.0); bmesh.ops.scale(bm, vec=(xb - xa - 0.02, hi - lo, 0.12), verts=r['verts'])
                bmesh.ops.translate(bm, vec=c, verts=r['verts'])
            out.append(_obj(f"ART_deck{zd}", bm, P['deck']))
    if cargo:
        for i, (x, y, z, sx, sy, sz, m) in enumerate(((-2.9, -5.6, 5.4, 1.2, 0.9, 1.6, 'crate'), (-1.4, -5.7, 5.4, 1.0, 0.8, 1.1, 'crate2'),
                                                   (-0.3, -5.6, 5.4, 0.9, 0.9, 1.8, 'crate'), (-1.5, -5.7, 6.5, 0.9, 0.7, 0.6, 'crate2'),
                                                   (-19.6, -4.4, 2.4, 2.4, 1.6, 1.6, 'crate'), (-17.0, -4.6, 2.4, 2.0, 1.4, 1.4, 'crate2'))):
            out.append(box(f"ART_crate{i}", (x, y, z + sz / 2), (sx, sy, sz), P[m], 0.05))
    for o in out: attach(o, "A_hull")
    return out

# ---------------------------------------------------------------- wing structure
UP = [(0.0, 0.0), (0.05, 0.3), (0.2, 0.5), (0.45, 0.46), (0.75, 0.26), (1.0, 0.04)]
LO = [(0.0, 0.0), (0.05, -0.27), (0.2, -0.38), (0.45, -0.3), (0.75, -0.15), (1.0, -0.03)]
def _g(tab, f):
    for (f0, g0), (f1, g1) in zip(tab, tab[1:]):
        if f0 <= f <= f1: return g0 + (g1 - g0) * (f - f0) / (f1 - f0)
    return tab[-1][1]
def wpt(st, s, y, f, g):
    """point on the wing: chord fraction f, height fraction g (of local thickness), at span y."""
    yy, le, te, z, t = a2._interp_st(st, y)
    return (le - f * (le - te), s * y, z + g * t)

def wing_inner(P, st, s, y0, y1, name, host, ribs=True, lines=True):
    out = []
    ys = [y0] + [p[0] for p in st if y0 < p[0] < y1] + [y1]
    for f in (0.2, 0.66):    # front + rear spars (webs with flange bars)
        rings = []
        for y in ys:
            gu, gl = _g(UP, f) - 0.06, _g(LO, f) + 0.06
            a = wpt(st, s, y, f, gl); b = wpt(st, s, y, f, gu)
            rings.append([(a[0] - 0.04, a[1], a[2]), (a[0] + 0.04, a[1], a[2]), (b[0] + 0.04, b[1], b[2]), (b[0] - 0.04, b[1], b[2])])
        out.append(loft3(f"{name}_spar{f}", rings, P['frame'], 0.0))
        FB = a2._Frames()
        for ya, yb in zip(ys, ys[1:]):
            for g in (_g(UP, f) - 0.07, _g(LO, f) + 0.07):
                FB.bar(wpt(st, s, ya, f, g), wpt(st, s, yb, f, g), 0.14)
        out.append(FB.done(f"{name}_flange{f}", P['frame']))
    if ribs:
        y = y0 + 0.35
        while y < y1 - 0.2:
            ring_ = []
            for f, g in UP + list(reversed(LO))[1:-1]:
                ff = min(0.97, max(0.03, f)); gg = g * 0.86
                ring_.append(wpt(st, s, y, ff, gg))
            rs = [[(p[0], p[1] - 0.03, p[2]) for p in ring_], [(p[0], p[1] + 0.03, p[2]) for p in ring_]]
            out.append(loft3(f"{name}_rib{y:.1f}", rs, P['frame'], 0.0))
            y += 0.85
    if lines:
        for f, g, r, m in ((0.27, -0.1, 0.07, 'fuel'), (0.31, 0.12, 0.04, 'hyd'), (0.34, 0.12, 0.04, 'hyd'), (0.58, 0.0, 0.08, 'cable')):
            pts = [wpt(st, s, y, f, g) for y in ys]
            out.append(pipe(f"{name}_line{f}", pts, r, P[m]))
    for o in out: attach(o, host)
    return out

# ---------------------------------------------------------------- engines
def engine_art(P, pre, s, pod, core=True):
    """replace the box intake + plain nozzles: round inlet with a fan, petal nozzles with heat tint + glow,
    heat-shield band, vent slots on the armour cheek; optional engine core inside (seen when damaged)."""
    xb_, xf_, yc, zc, w, h = pod; Y = s * yc; host = f"{pre}{s}"
    for o in list(bpy.data.objects):
        if o.name.startswith(host + "_intake") or o.name.startswith(host + "_noz"): bpy.data.objects.remove(o, do_unlink=True)
    body = bpy.data.objects[host]
    # inlet recess (kept faces, dark duct)
    zi = zc + 0.3; ri = 1.08
    bm = bmesh.new(); r_ = bmesh.ops.create_cone(bm, cap_ends=True, segments=24, radius1=ri, radius2=ri, depth=1.6)
    bmesh.ops.rotate(bm, verts=r_['verts'], cent=(0, 0, 0), matrix=Matrix.Rotation(math.pi / 2, 3, 'Y'))
    bmesh.ops.translate(bm, vec=(xf_ - 0.2, Y, zi), verts=r_['verts'])
    cut(body, bm, keep=P['dark'])
    out = []
    lip = annulus(f"{host}_lip", xf_ + 0.02, Y, zi, ri + 0.12, ri - 0.02, 0.18, P['steel'], 28); out.append(lip)
    fan = _cyl(f"{host}_fan", Vector((xf_ - 0.95, Y, zi)), (1, 0, 0), ri - 0.05, 0.1, P['fan'], 28); out.append(fan)
    bm = bmesh.new(); r_ = bmesh.ops.create_cone(bm, cap_ends=True, segments=16, radius1=0.36, radius2=0.02, depth=0.7)
    bmesh.ops.rotate(bm, verts=r_['verts'], cent=(0, 0, 0), matrix=Matrix.Rotation(math.pi / 2, 3, 'Y'))
    bmesh.ops.translate(bm, vec=(xf_ - 0.55, Y, zi), verts=r_['verts']); out.append(_obj(f"{host}_spinner", bm, P['steel']))
    FB = a2._Frames()
    for k in range(16):
        a = 2 * math.pi * k / 16; d = Vector((0, math.cos(a), math.sin(a)))
        c = Vector((xf_ - 0.86, Y, zi))
        FB.bar(c + d * 0.34 + Vector((0.05, 0, 0)), c + d * (ri - 0.1) + Vector((-0.05, 0, 0)), 0.07)
    out.append(FB.done(f"{host}_blades", P['fan']))
    # twin petal nozzles (open, so the hot inside shows)
    R0 = h * 0.44
    for zz in (zc + h * 0.42, zc - h * 0.42):
        st = [(xb_ + 0.2, 0.95, 0), (xb_ - 0.08, 1.03, 0), (xb_ - 0.3, 1.0, 0), (xb_ - 0.78, 0.86, 0), (xb_ - 1.15, 0.93, 1)]
        bm = bmesh.new(); rings = []
        for x, k, petal in st:
            ring_ = []
            for i in range(32):
                a = 2 * math.pi * i / 32; rr = R0 * k * ((0.97 if i % 2 == 0 else 0.9) if petal else 1.0)
                ring_.append(bm.verts.new((x, Y + rr * math.cos(a), zz + rr * math.sin(a))))
            rings.append(ring_)
        for a_, b_ in zip(rings, rings[1:]):
            for i in range(32):
                j = (i + 1) % 32; bm.faces.new((a_[i], a_[j], b_[j], b_[i]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        o = _obj(f"{host}_nozzle{zz:.1f}", bm, P['heat'], 0.0); sol = o.modifiers.new("t", 'SOLIDIFY'); sol.thickness = 0.06
        out.append(o)
        out.append(_cyl(f"{host}_turb{zz:.1f}", Vector((xb_ + 0.05, Y, zz)), (1, 0, 0), R0 * 0.82, 0.12, P['fan'], 24))
        g = _cyl(f"{host}_noglow{zz:.1f}", Vector((xb_ - 0.05, Y, zz)), (1, 0, 0), R0 * 0.62, 0.04, P['glow'], 24); out.append(g)
        FB = a2._Frames()
        for k in range(10):
            a = 2 * math.pi * k / 10 + 0.3; d = Vector((0, math.cos(a), math.sin(a)))
            FB.bar(Vector((xb_ - 0.12, Y, zz)) + d * 0.2, Vector((xb_ - 0.12, Y, zz)) + d * R0 * 0.8, 0.06)
        out.append(FB.done(f"{host}_vanes{zz:.1f}", P['fan']))
    # heat-shield band round the aft end
    band = []
    for x, k in ((xb_ + 0.02, 0.905 * 1.012), (xb_ + 0.95, 0.995 * 1.012)):
        band.append((x, a2.pod_ring(Y, zc, w, h, k)))
    out.append(loft(f"{host}_shield", band, P['shield'], 0.03))
    # cheek vent slots + access panel lines
    ch = bpy.data.objects.get(host.replace("pod", "cheek"))
    if ch is not None:
        yo = yc + w + 0.05 + 0.34 - 0.125 + 0.03
        x0, x1 = xb_ + 1.4, xb_ + 3.0
        for i in range(6):
            x = x0 + (x1 - x0) * i / 5
            out.append(box(f"{host}_vent{i}", (x, s * yo, zc), (0.1, 0.06, h * 0.9), P['dark'], 0.0))
        for xx in (xf_ - 3.2, xf_ - 5.4):
            out.append(box(f"{host}_seamv{xx:.1f}", (xx, s * yo, zc), (0.05, 0.05, h * 1.2), P['dark'], 0.0))
        out.append(box(f"{host}_latch", (xf_ - 3.45, s * (yo + 0.02), zc + h * 0.3), (0.3, 0.06, 0.16), P['orange'], 0.01))
    if core: out += engine_core(P, host, pod, s)
    for o in out: attach(o, host)
    return out

def annulus(name, x, y, z, ro, ri, L, m, n=24):
    bm = bmesh.new(); rs = []
    for dx in (0.0, -L):
        for r in (ro, ri):
            rs.append([bm.verts.new((x + dx, y + r * math.cos(2 * math.pi * i / n), z + r * math.sin(2 * math.pi * i / n))) for i in range(n)])
    o0, i0, o1, i1 = rs
    for i in range(n):
        j = (i + 1) % n
        for a, b in ((o0, i0), (i0, i1), (i1, o1), (o1, o0)): bm.faces.new((a[i], a[j], b[j], b[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return _obj(name, bm, m, 0.0)

def engine_core(P, host, pod, s):
    xb_, xf_, yc, zc, w, h = pod; Y = s * yc; c = lambda x, z=zc: Vector((x, Y, z)); out = []
    X = lambda d: xf_ - d
    out.append(_cyl(f"{host}_core_comp", c((X(1.1) + X(4.4)) / 2, zc + 0.2), (1, 0, 0), 0.82, 3.3, P['steel'], 20))
    for i in range(7):
        out.append(_cyl(f"{host}_core_rib{i}", c(X(1.3 + i * 0.5), zc + 0.2), (1, 0, 0), 0.92, 0.08, P['dark'], 20))
    out.append(_cyl(f"{host}_core_comb", c((X(4.4) + X(5.9)) / 2, zc + 0.1), (1, 0, 0), 1.08, 1.5, P['heat'], 20))
    for i in range(8):
        a = 2 * math.pi * i / 8
        out.append(_cyl(f"{host}_core_can{i}", c(X(5.15), zc + 0.1 + 1.12 * math.sin(a)) + Vector((0, 1.12 * math.cos(a), 0)), (1, 0, 0), 0.13, 0.9, P['heat'], 8))
    out.append(_cyl(f"{host}_core_turb", c((X(5.9) + X(7.1)) / 2, zc), (1, 0, 0), 0.92, 1.2, P['heat'], 20))
    for zz in (zc + h * 0.42, zc - h * 0.42):
        out.append(beam(f"{host}_core_duct{zz:.1f}", c(X(7.0), zc + (zz - zc) * 0.3), c(xb_ + 0.35, zz), 1.0, 1.0, P['heat'], 0.25))
    out.append(box(f"{host}_core_gbox", c(X(2.6), zc - 1.25), (1.4, 0.9, 0.6), P['dark'], 0.06))
    out.append(_cyl(f"{host}_core_pump", c(X(3.6), zc - 1.3) + Vector((0, 0.45, 0)), (1, 0, 0), 0.22, 0.8, P['fuel'], 10))
    out.append(pipe(f"{host}_core_fuel", [tuple(c(X(3.6), zc - 1.3) + Vector((0, 0.45, 0))), tuple(c(X(4.6), zc - 1.25) + Vector((0, 0.6, 0))),
                                          tuple(c(X(5.1), zc - 0.95) + Vector((0, 0.7, 0)))], 0.06, P['fuel']))
    out.append(pipe(f"{host}_core_hyd", [tuple(c(X(2.0), zc - 0.95) + Vector((0, -0.5, 0))), tuple(c(X(5.0), zc - 1.0) + Vector((0, -0.75, 0))),
                                         tuple(c(X(6.6), zc - 0.95) + Vector((0, -0.6, 0)))], 0.04, P['hyd']))
    out.append(pipe(f"{host}_core_pwr", [tuple(c(X(1.6), zc + 1.0)), tuple(c(X(4.0), zc + 1.25)), tuple(c(X(7.0), zc + 1.1))], 0.07, P['cable']))
    return out

# ---------------------------------------------------------------- cockpit
def cockpit(P):
    """hollow the flight deck behind the panes (cabin walls), proper seats + consoles + screens, warm cabin lamp."""
    Rn = a2.NOSE_VARIANTS[a2.NOSE]
    def lerp(r0, r1, t): return [tuple(a + (b - a) * t for a, b in zip(p, q)) for p, q in zip(r0, r1)]
    cav = [lerp(Rn[2], Rn[3], 0.36), Rn[3], Rn[4], Rn[5], lerp(Rn[5], Rn[6], 0.42)]
    rings = []
    for r in cav:
        yz = inset([(p[1], p[2]) for p in r], 0.13)
        rings.append([(p[0], y, max(z, 5.22)) for p, (y, z) in zip(r, yz)])
    bm = bmesh.new(); vr = [[bm.verts.new(p) for p in r] for r in rings]; n = len(vr[0])
    for a, b in zip(vr, vr[1:]):
        for i in range(n):
            j = (i + 1) % n; bm.faces.new((a[i], a[j], b[j], b[i]))
    bm.faces.new(list(reversed(vr[0]))); bm.faces.new(vr[-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    # pane openings
    for (i, k, u0, u1, t0, t1) in a2.NOSE_PANES[a2.NOSE]:
        sides = [(k, t0, t1)] if k == 9 else [(k, t0, t1), (8 - k, 1 - t1, 1 - t0)]
        for kk, ta, tb in sides:
            q = [a2._ruled(Rn, i, kk, u, t) for u, t in ((u0, ta), (u1, ta), (u1, tb), (u0, tb))]
            cen = sum((p for p, nn in q), Vector()) / 4
            pts = [cen + (p - cen) * 0.9 for p, nn in q]; nn = sum((nn for p, nn in q), Vector()).normalized()
            vs = [bm.verts.new(p - nn * 0.5) for p in pts] + [bm.verts.new(p + nn * 0.3) for p in pts]
            bmesh.ops.convex_hull(bm, input=vs)
    nose = bpy.data.objects["A_nose"]
    cut(nose, bm, keep=P['cabin'], self_=True)
    out = []
    # floor + seats + consoles
    out.append(box("ART_ckfloor", (24.3, 0, 5.2), (4.6, 2.6, 0.1), P['deck'], 0.02))
    for s in (-1, 1):
        y = s * 0.85
        out += [box(f"ART_seatbase{s}", (24.25, y, 5.45), (0.35, 0.35, 0.4), P['dark'], 0.03),
                box(f"ART_seatpan{s}", (24.35, y, 5.72), (0.62, 0.58, 0.14), P['seat'], 0.04),
                beam(f"ART_seatback{s}", (24.0, y, 5.75), (23.85, y, 6.6), 0.14, 0.58, P['seat'], 0.04, ),
                box(f"ART_seathead{s}", (23.84, y, 6.72), (0.14, 0.34, 0.26), P['seat'], 0.04),
                box(f"ART_sidecon{s}", (24.6, s * 1.55, 5.55), (1.3, 0.42, 0.62), P['dark'], 0.04),
                box(f"ART_sidescr{s}", (24.6, s * 1.55, 5.87), (0.5, 0.3, 0.02), P['screen2'], 0.0)]
        # seated pilot (suit white, dark visor)
        out += [box(f"ART_ptorso{s}", (24.15, y, 6.15), (0.3, 0.44, 0.62), P['cowl'], 0.06),
                beam(f"ART_pthigh{s}", (24.25, y, 5.86), (24.7, y, 5.9), 0.3, 0.4, P['cowl'], 0.04),
                beam(f"ART_pshin{s}", (24.7, y, 5.85), (24.85, y, 5.35), 0.18, 0.36, P['cowl'], 0.03),
                beam(f"ART_parm{s}", (24.2, y + s * 0.27, 6.3), (24.65, y + s * 0.22, 5.98), 0.12, 0.12, P['cowl'], 0.03)]
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.15, location=(24.2, y, 6.63), segments=12, ring_count=8)
        hd = bpy.context.object; hd.name = f"ART_phead{s}"; hd.data.materials.append(P['cowl']); out.append(hd)
        out.append(box(f"ART_pvisor{s}", (24.32, y, 6.65), (0.06, 0.2, 0.1), P['dark'], 0.02))
    # dash: sloped console under the windscreen with screens
    out.append(loft("ART_dash", [(25.35, [(1.2, 5.25), (1.2, 6.0), (-1.2, 6.0), (-1.2, 5.25)]),
                                 (26.35, [(1.0, 5.25), (1.0, 6.25), (-1.0, 6.25), (-1.0, 5.25)])], P['dark'], 0.04))
    for j, (yy, m) in enumerate(((-0.75, 'screen'), (-0.25, 'screen2'), (0.25, 'screen'), (0.75, 'screen2'))):
        out.append(beam(f"ART_scr{j}", (25.42, yy, 6.03), (26.0, yy, 6.18), 0.02, 0.4, P[m], 0.0))
    for o in out: attach(o, "A_nose")
    # cabin lamp
    ld = bpy.data.lights.new("ART_cablamp", 'POINT'); ld.energy = 4; ld.color = (1.0, 0.78, 0.55); ld.shadow_soft_size = 0.3
    lo = bpy.data.objects.new("ART_cablamp", ld); bpy.context.scene.collection.objects.link(lo); lo.location = (25.6, 0, 6.7)
    attach(lo, "A_nose")
    for o in list(bpy.data.objects):
        if o.name.startswith(("A_seat", "A_pilot", "A_console")) or (o.name.startswith("Sphere") and o.matrix_world.translation.x > 20):
            bpy.data.objects.remove(o, do_unlink=True)
    return out

# ---------------------------------------------------------------- booleans with see-through holes
def cut(o, cbm, keep=None, rim=0.0, holes=(), self_=False):
    """cut cutter mesh (model coords) out of o. keep = material for the cut walls (recess / cabin);
    otherwise the walls are deleted (a real hole through the skin) and a thin bare-metal rim is added."""
    global CUTMAT
    CUTMAT = CUTMAT or mat("cutmat", (1, 0, 1))
    bake(o)
    c = _obj("ART_cutter", cbm, CUTMAT); bpy.context.view_layer.update(); c.matrix_world = o.matrix_world.copy()
    m = o.modifiers.new("cut", 'BOOLEAN'); m.operation = 'DIFFERENCE'; m.solver = 'EXACT'; m.object = c
    m.material_mode = 'TRANSFER'; m.use_self = self_
    bake(o); bpy.data.objects.remove(c, do_unlink=True)
    me = o.data; names = [mm.name if mm else "" for mm in me.materials]
    if "cutmat" not in names: return
    ci = names.index("cutmat")
    bm = bmesh.new(); bm.from_mesh(me)
    cf = [f for f in bm.faces if f.material_index == ci]
    if keep is not None:
        if keep.name not in names: me.materials.append(keep); names.append(keep.name)
        ki = names.index(keep.name)
        for f in cf: f.material_index = ki
    else:
        bmesh.ops.delete(bm, geom=cf, context='FACES_ONLY')
        loose = [v for v in bm.verts if not v.link_faces]; bmesh.ops.delete(bm, geom=loose, context='VERTS')
        if rim > 0:
            bare = bpy.data.materials["baremetal"]
            if bare.name not in names: me.materials.append(bare); names.append(bare.name)
            bi = names.index(bare.name)
            bd = [e for e in bm.edges if len(e.link_faces) == 1]
            r = bmesh.ops.extrude_edge_only(bm, edges=bd)
            for v in [g for g in r['geom'] if isinstance(g, bmesh.types.BMVert)]:
                hc = min(holes, key=lambda h: (v.co - Vector(h[0])).length) if holes else ((0, 0, 0), (0, 0, 1))
                v.co -= Vector(hc[1]) * rim
            for f in [g for g in r['geom'] if isinstance(g, bmesh.types.BMFace)]: f.material_index = bi
    bm.to_mesh(me); bm.free(); me.update()

def star_cutter(bm, c, n, r, depth=(0.6, 0.4), pts=11, jag=0.3, seed=1, rect=None):
    """jagged hole outline (or a rectangle) in the plane normal to n, extruded through the skin."""
    rr = random.Random(seed); n = Vector(n).normalized(); c = Vector(c)
    u = n.cross(Vector((0, 0, 1)) if abs(n.z) < 0.9 else Vector((1, 0, 0))).normalized(); v = n.cross(u)
    if rect:
        hu, hv = rect; ring = [c + u * a + v * b for a, b in ((-hu, -hv), (hu, -hv), (hu, hv), (-hu, hv))]
    else:
        ring = []
        for i in range(pts):
            a = 2 * math.pi * i / pts + rr.uniform(-0.15, 0.15); k = r * (1 + rr.uniform(-jag, jag) * (1.6 if i % 2 else 0.6))
            ring.append(c + (u * math.cos(a) + v * math.sin(a)) * k)
    vs = [bm.verts.new(p - n * depth[0]) for p in ring] + [bm.verts.new(p + n * depth[1]) for p in ring]
    k = len(ring); a, b = vs[:k], vs[k:]
    for i in range(k):
        j = (i + 1) % k; bm.faces.new((a[i], a[j], b[j], b[i]))
    bm.faces.new(list(reversed(a))); bm.faces.new(b)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[-(k + 2):])
    return ring, u, v

def petals(name, ring, c, n, inward=True, m=None, seed=3, frac=0.7, ang=(45, 80)):
    """torn metal petals round a hole: bent into the hull for a hit from outside, out for a burst from inside."""
    rr = random.Random(seed); bm = bmesh.new(); n = Vector(n).normalized(); c = Vector(c)
    k = len(ring)
    for i in range(k):
        if rr.random() > frac: continue
        a, b = ring[i], ring[(i + 1) % k]; tip = c + ((a + b) / 2 - c) * rr.uniform(0.15, 0.45)
        ax = (b - a).normalized(); th = math.radians(rr.uniform(*ang)) * (1 if inward else -1)
        # rotate the tip about the base edge; sign picked so inward goes along -n
        Rm = Matrix.Rotation(th, 3, ax); t2 = a + Rm @ (tip - a)
        if (t2 - tip).dot(-n if inward else n) < 0: t2 = a + Matrix.Rotation(-th, 3, ax) @ (tip - a)
        vs = [bm.verts.new(a), bm.verts.new(b), bm.verts.new(t2)]; bm.faces.new(vs)
    return _obj(name, bm, m, 0.0)

def flap(name, a, b, d0, nrm, L, n=4, total=120.0, m=None, seed=5):
    """curled torn skin panel: hinged on a-b, starting along d0 in the surface, curling away along nrm."""
    rr = random.Random(seed); a, b, d0, nrm = Vector(a), Vector(b), Vector(d0).normalized(), Vector(nrm).normalized()
    ax = (b - a).normalized(); cols = 6
    th = math.radians(total) / n
    if (Matrix.Rotation(th, 3, ax) @ d0).dot(nrm) < 0: th = -th
    rows = [[a + (b - a) * j / cols for j in range(cols + 1)]]
    for i in range(1, n + 1):
        d = Matrix.Rotation(th * i, 3, ax) @ d0; seg = L / n
        row = [p + d * seg * (rr.uniform(0.5, 1.1) if i == n else 1.0) for p in rows[-1]]
        rows.append(row)
    bm = bmesh.new(); vr = [[bm.verts.new(p) for p in r] for r in rows]
    for r0, r1 in zip(vr, vr[1:]):
        for j in range(cols): bm.faces.new((r0[j], r0[j + 1], r1[j + 1], r1[j]))
    return _obj(name, bm, m, 0.0)

def rot_about(o, p, axis, deg, host_mw=None):
    """turn object o about a line (point p, axis) given in model coords."""
    H = host_mw or bpy.data.objects["A_hull"].matrix_world
    Rm = Matrix.Translation(p) @ Matrix.Rotation(math.radians(deg), 4, Vector(axis)) @ Matrix.Translation(-Vector(p))
    o.matrix_world = H @ Rm @ H.inverted() @ o.matrix_world

# ---------------------------------------------------------------- stencils
def stencil(text, c, side, size, m, up=(0, 0, 1), top=False, rot=0.0, name=None):
    cu = bpy.data.curves.new(name or f"ST_{text}", 'FONT'); cu.body = text; cu.size = size; cu.align_x = 'CENTER'; cu.align_y = 'CENTER'
    cu.extrude = 0.0; cu.offset = 0.0
    o = bpy.data.objects.new(name or f"ST_{text}", cu); bpy.context.scene.collection.objects.link(o); cu.materials.append(m)
    if top: o.rotation_euler = (0, 0, math.radians(rot))
    else: o.rotation_euler = (math.radians(90), 0, 0 if side < 0 else math.pi)
    o.location = c; bpy.context.view_layer.update()
    me = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    mo = bpy.data.objects.new(o.name, me); bpy.context.scene.collection.objects.link(mo); mo.matrix_world = o.matrix_world.copy()
    bpy.data.objects.remove(o, do_unlink=True)
    bpy.context.view_layer.update()
    me.transform(mo.matrix_world); mo.matrix_world = Matrix.Identity(4)   # back to model coords
    return mo

def livery_parts(P, livery):
    """stencils (and the trader's patch plates) on both flanks of the hold, the engine cheeks and the wings."""
    d1 = mat("decal_1", (0.1, 0.1, 0.1)); d2 = mat("decal_2", (0.8, 0.4, 0.1)); out = []
    for s in (-1, 1):
        yf = s * (8.6 + 0.025)
        if livery == "factory":
            out.append(stencil("BR-58  0214", (-10.2, yf, 7.45), s, 0.5, d1, name=f"ST_reg{s}"))
            out.append(stencil("BRASK HEAVY", (-10.2, yf, 6.55), s, 0.34, d1, name=f"ST_maker{s}"))
            out.append(stencil("RAMP", (-24.6, s * (sec_at(-24.6)[4] + 0.025), 8.4), s, 0.3, d2, name=f"ST_ramp{s}"))
        else:
            out.append(stencil("HALDEN", (-10.1, yf, 7.5), s, 0.85, d2, name=f"ST_co1{s}"))
            out.append(stencil("HAULAGE", (-10.1, yf, 6.5), s, 0.85, d2, name=f"ST_co2{s}"))
            out.append(stencil("HX-4471", (-10.1, yf, 5.65), s, 0.4, d1, name=f"ST_reg{s}"))
            out.append(stencil("CARGO", (-24.6, s * (sec_at(-24.6)[4] + 0.025), 8.4), s, 0.42, d2, name=f"ST_cargo{s}"))
        for pre, pod, num in (("A_fpod", a2.FPOD, "1" if s > 0 else "2"), ("A_rpod", a2.RPOD, "3" if s > 0 else "4")):
            xb_, xf_, yc, zc, w, h = pod
            o = stencil(f"ENG {num}", ((xb_ + xf_) / 2 + 1.2, s * (yc + w + 0.05 + 0.34 - 0.125 + 0.05), zc + 0.9), s, 0.42,
                        d1 if livery == "factory" else d2, name=f"ST_eng{pre}{s}")
            attach(o, f"{pre}{s}"); out.append(o)
        for nm, st in (("A_fstrut", a2.MOUNTS["A"]["f"]), ("A_rstrut", a2.MOUNTS["A"]["r"])):
            p = wpt(st, s, 9.2, 0.45, 0.52)
            o = stencil("NO STEP", (p[0], p[1], p[2] + 0.01), s, 0.26, d1, top=True, rot=90 if s < 0 else -90, name=f"ST_ns{nm}{s}")
            attach(o, f"{nm}{s}"); out.append(o)
    if livery == "trader":   # riveted repair patches from old damage + mismatched replacement plates
        pa, pb = mat("patch_a", (0.4, 0.4, 0.4)), mat("patch_b", (0.4, 0.45, 0.33))
        rr = random.Random(11)
        for s in (-1, 1):
            for x, z, w_, h_ in ((-12.4, 7.9, 0.9, 0.6), (-8.0, 5.6, 1.1, 0.5), (0.4, 7.8, 0.8, 0.7), (-12.0, 5.5, 0.6, 0.5)):
                out.append(box(f"ART_patch{s}{x}", (x, s * (8.6 + 0.02), z), (w_, 0.03, h_), pa if rr.random() < 0.5 else pb, 0.01))
    for o in out:
        if not any(o is a for a, _ in ATTACH): attach(o, "A_hull")
    return out

# ---------------------------------------------------------------- damage
F = art_look.FIELDS
def fld(**k): F.append(k)

DAMAGE_STAGES = ["clean", "light", "heavy", "wrecked"]

def damage(P, stage, landed=True):
    """stage 1 light, 2 heavy, 3 wrecked. The story: raiders caught the ship on its right side in flight, one
    engine burst, a fire in engineering vented through the roof, then a hard landing. Damage builds up in that
    order: armour first, then skin, then frame; parts hang from their last joint before they go."""
    F.clear()
    if stage <= 0: return []
    s = -1; out = []
    FP, RP = a2.FPOD, a2.RPOD; fst, rst = a2.MOUNTS["A"]["f"], a2.MOUNTS["A"]["r"]
    fcen = Vector(((FP[0] + FP[1]) / 2, s * FP[2], FP[3])); rcen = Vector(((RP[0] + RP[1]) / 2, s * RP[2], RP[3]))
    # --- 1 light: glancing hits on armour, belly scrape, cracked side pane, one engine running rich
    for c, r in (((-18.9, -7.35, 6.6), 0.7), ((-17.3, -7.35, 5.3), 0.55), ((-9.0, -8.65, 7.4), 0.6), ((-4.6, -8.65, 6.0), 0.45),
                 ((rcen.x + 1.5, s * (RP[2] + RP[4] + 0.4), RP[3] + 0.8), 0.7)):
        fld(kind="graze", c=c, r=r * 1.3, dir=(-1, 0, 0))
    fld(kind="scrape", c=(14.5, 0, 1.4), dir=(-1, 0, 0), L=26, w=3.0)
    fld(kind="soot", c=(FP[0] + 0.1, s * FP[2], FP[3]), dir=(1, 0, 0), L=2.2, w=2.8, a=0.7)
    cracks = [(pane_centre(-1), 0.55)]
    if stage >= 2:
        # the side-bay armour door took the burst: hanging by one hinge (heavy), gone (wrecked); rounds went through the bay behind it
        door = bpy.data.objects.get("A_baydoor-1")
        if door and stage == 2:
            rot_about(door, Vector((-7.0, -8.66, 7.8)), (0, 1, 0), 34)
            rot_about(door, Vector((-7.0, -8.66, 7.8)), (1, 0, 0), 8)
        elif door:
            bpy.data.objects.remove(door, do_unlink=True)
            for i in range(4):
                for j in range(3):
                    out.append(attach(box(f"ART_stud{i}{j}", (-6.75 + i * 0.83, -8.64, 5.6 + j * 1.0), (0.08, 0.05, 0.08), P['steel'], 0.0), "A_hull"))
        fld(kind="primer", c=(-5.5, -8.6, 6.6), half=(1.5, 0.3, 1.2))
        holes = [((-2.6, -8.6, 7.1), (0, -1, 0), 0.38, ("A_bay-1",), (0.7, 0.4)), ((-1.0, -8.6, 6.0), (0, -1, 0), 0.3, ("A_bay-1",), (0.7, 0.4))]
        if stage >= 3: holes = [((-1.8, -8.6, 6.6), (0, -1, 0), 1.5, ("A_bay-1", "A_hull"), (2.3, 0.4))]
        # engineering fire vented through the roof between the spine plates
        holes.append(((3.6, -1.4, 10.93), (0, 0, 1), 0.6 if stage == 2 else 1.1, ("A_hull", "A_tier"), (1.7, 0.6)))
        hull_holes(P, holes, stage)
        for (c, n, r, t_, d_) in holes:
            fld(kind="scorch", c=c, r=r * 3.0)
        fld(kind="soot", c=(3.6, -1.4, 10.9), dir=(-1, 0, 0), L=12.0 if stage == 2 else 18.0, w=2.0 if stage == 2 else 3.0)
        fld(kind="soot", c=(-1.8, -8.6, 7.0), dir=(-1, 0, 0.35), L=5.0, w=1.2, a=0.6)
        # rear-right engine cheek blown off (gone), front-right engine burst from inside
        for nm in ("A_rcheek-1", "A_fcheek-1"):
            o = bpy.data.objects.get(nm)
            if o: bpy.data.objects.remove(o, do_unlink=True)
        for o in list(bpy.data.objects):
            if o.name.startswith(("A_fpod-1_vent", "A_fpod-1_seamv", "A_fpod-1_latch", "A_rpod-1_vent", "A_rpod-1_seamv", "A_rpod-1_latch", "ST_engA_fpod-1", "ST_engA_rpod-1")):
                bpy.data.objects.remove(o, do_unlink=True)
        pod = bpy.data.objects["A_fpod-1"]
        for o in list(bpy.data.objects):
            if o.name.startswith(("A_fpod-1_seam", "A_fpod-1_tab")): bpy.data.objects.remove(o, do_unlink=True)
        hc = (fcen.x - 1.0, s * (FP[2] + FP[4]), FP[3] + 0.2); hr = 1.05 if stage == 2 else 1.5
        bm = bmesh.new(); ring, u, v = star_cutter(bm, hc, (0, s, 0), hr, depth=(0.7, 0.4), pts=13, seed=21)
        cut(pod, bm, rim=0.05, holes=[(hc, (0, s, 0))])
        out.append(attach(petals("ART_podpetals", ring, hc, (0, s, 0), inward=False, m=pod.data.materials[0], seed=4, ang=(50, 100)), "A_fpod-1"))
        fld(kind="scorch", c=hc, r=hr * 2.4); fld(kind="soot", c=hc, dir=(-1, 0, 0), L=9.0, w=2.2)
        fld(kind="bare", c=(rcen.x + 1.0, s * (RP[2] + RP[4]), RP[3] + 0.4), r=2.2)
        fld(kind="soot", c=(rcen.x + 2.5, s * (RP[2] + RP[4]), RP[3] + 0.6), dir=(-1, 0, 0), L=6.0, w=1.4, a=0.6)
        # wing top panel next to the burst engine peeled open (spars, ribs and lines show)
        wing = bpy.data.objects["A_fstrut-1"]
        y0, y1 = 8.35, 9.75; f0, f1 = 0.22, 0.62
        pa_, pb_ = wpt(fst, s, (y0 + y1) / 2, f0, 0), wpt(fst, s, (y0 + y1) / 2, f1, 0)
        zt = max(wpt(fst, s, y, f, 0.6)[2] for y in (y0, y1) for f in (f0, f1))
        bm = bmesh.new(); r_ = bmesh.ops.create_cube(bm, size=1.0)
        bmesh.ops.scale(bm, vec=(pa_[0] - pb_[0], y1 - y0, 1.2), verts=r_['verts'])
        zm = (wpt(fst, s, (y0 + y1) / 2, 0.4, 0.0)[2])
        bmesh.ops.translate(bm, vec=((pa_[0] + pb_[0]) / 2, s * (y0 + y1) / 2, zm + 0.62), verts=r_['verts'])
        cut(wing, bm, rim=0.03, holes=[((pa_[0], s * y0, zm + 0.5), (0, 0, 1))])
        if stage == 2:
            a = (pb_[0], s * y0, wpt(fst, s, y0, f1, 0.42)[2]); b = (pb_[0], s * y1, wpt(fst, s, y1, f1, 0.42)[2])
            out.append(attach(flap("ART_wingflap", a, b, (1, 0, 0), (0, 0, 1), (pa_[0] - pb_[0]) * 0.95, n=5, total=150, m=wing.data.materials[0]), "A_fstrut-1"))
        fld(kind="scorch", c=((pa_[0] + pb_[0]) / 2, s * (y1 + 0.3), zt), r=1.6)
        # outer gear door torn off on touchdown (lies beside the leg when landed); sponson nose scraped
        door = [o for o in bpy.data.objects if o.name.startswith("A_fbay-1_doorout")]
        if landed: debris_door(door, (12.0, -12.9), 14)
        else:
            for o in door: bpy.data.objects.remove(o, do_unlink=True)
        fld(kind="scrape", c=(13.4, -8.8, 1.3), dir=(-1, 0, 0), L=6.5, w=1.6)
        fld(kind="scorch", c=(23.2, -3.0, 6.3), r=0.9)
        cracks.append((pane_centre(-1, rank=1), 0.5))
        # rear-right fin bent outward
        fin = bpy.data.objects.get("A_rpod-1_fin")
        if fin and stage == 2:
            rot_about(fin, Vector((RP[0] + 2.8, s * (RP[2] + RP[4] * 0.55), RP[3] + RP[5])), (1, 0, 0), 24, fin.matrix_world.copy())
    if stage >= 3:
        fin = bpy.data.objects.get("A_rpod-1_fin")
        if fin: bpy.data.objects.remove(fin, do_unlink=True)
        fld(kind="bare", c=(RP[0] + 2.8, s * (RP[2] + RP[4] * 0.55), RP[3] + RP[5]), r=1.4)
        for o in list(bpy.data.objects):
            if o.name.startswith("A_antenna"): bpy.data.objects.remove(o, do_unlink=True)
        tz = a2.tier_top(2.0)
        out.append(attach(beam("ART_antstub", (1.4, 2.4, tz + 0.85), (1.1, 2.4, tz + 1.25), 0.12, 0.12, P['frame']), "A_hull"))
        out.append(attach(beam("ART_antfall", (0.2, 2.9, tz + 0.12), (-1.6, 3.4, tz + 0.08), 0.12, 0.12, P['frame']), "A_hull"))
        # flank plate hanging by its last bolt
        hp = bpy.data.objects.get("A_sidepl-11")
        if hp:
            rot_about(hp, Vector((4.6, -7.1, 7.2)), (0, 1, 0), -28)
            rot_about(hp, Vector((4.6, -7.1, 7.2)), (1, 0, 0), -9)
        fld(kind="primer", c=(3.2, -7.0, 6.0), half=(1.6, 0.3, 1.3))
        # the weakened wing bay gave way: outer wing + pod hang 16 deg, held by the lower skin and the lines
        out += break_wing(P, stage, landed)
        cracks = cracks[1:]
        shatter(P)
        if landed:
            for i, (x, y, sx, sy, yaw) in enumerate(((9.5, -16.8, 1.4, 0.9, 30), (7.6, -18.2, 0.8, 0.6, -20), (11.0, -19.0, 1.0, 0.5, 70))):
                o = box(f"ART_debris{i}", (0, 0, 0), (sx, sy, 0.05), bpy.data.materials["paint"], 0.01)
                o.matrix_world = Matrix.Translation((x, y, 0.06)) @ Matrix.Rotation(math.radians(yaw), 4, 'Z') @ Matrix.Rotation(math.radians(8), 4, 'X')
                out.append(o)
    art_look.glass_mat(cracks)
    return out

def pane_centre(s, rank=0):
    """centre (model coords) of a side pane on the right (-y) side: rank 0 = the biggest side pane."""
    w = bpy.data.objects["A_win"]; me = w.data
    cs = sorted([(f.area, f.center.copy()) for f in me.polygons if f.center.y * s > 1.2 and abs(f.normal.y) > 0.4], key=lambda a: -a[0])
    return tuple(cs[min(rank, len(cs) - 1)][1]) if cs else (25, -2, 7)

def shatter(P):
    """the cracked side pane gives way: glass gone, a few shards stay in the frame."""
    w = bpy.data.objects["A_win"]; c = Vector(pane_centre(-1))
    bm = bmesh.new(); bm.from_mesh(w.data)
    f = min(bm.faces, key=lambda f: (f.calc_center_median() - c).length)
    vs = [v.co.copy() for v in f.verts]; nn = f.normal.copy()
    bmesh.ops.delete(bm, geom=[f], context='FACES_ONLY'); bm.to_mesh(w.data); bm.free()
    bm = bmesh.new(); rr = random.Random(9)
    for i in range(4):
        a, b = vs[i], vs[(i + 1) % 4]; cen = sum(vs, Vector()) / 4
        t = rr.uniform(0.2, 0.6); p = a + (b - a) * t
        q = p + (cen - p) * rr.uniform(0.25, 0.5) + (b - a).normalized() * rr.uniform(-0.1, 0.1)
        bm.faces.new((bm.verts.new(a + (b - a) * max(0, t - 0.25)), bm.verts.new(a + (b - a) * min(1, t + 0.2)), bm.verts.new(q)))
    o = _obj("ART_shards", bm, art_look.glass_mat(), 0.0); attach(o, "A_nose")
    fld(kind="scorch", c=tuple(c + Vector((0, -0.3, -0.4))), r=1.0)

def hull_holes(P, holes, stage):
    """weapon hits through the skin (petals bent in) and the roof burst (petals out); frames show behind.
    holes = [(centre, normal, r, target objects, (depth in, depth out))]"""
    by = {}
    rings = []
    for i, (c, n, r, targets, dep) in enumerate(holes):
        bm = bmesh.new()
        ring, u, v = star_cutter(bm, c, n, r, depth=dep, pts=13 if r > 1 else 11, jag=0.35, seed=31 + i)
        rings.append((ring, c, n, r))
        for t in targets: by.setdefault(t, []).append(bm.copy())
        bm.free()
    for t, bms in by.items():
        big = bmesh.new()
        for b in bms:
            me = bpy.data.meshes.new("tmp"); b.to_mesh(me); big.from_mesh(me); bpy.data.meshes.remove(me); b.free()
        cut(bpy.data.objects[t], big, rim=0.06, holes=[(c, n) for c, n, r, tg, d in holes], self_=True)
    for i, (ring, c, n, r) in enumerate(rings):
        roof = n[2] > 0.5
        o = petals(f"ART_petals{i}", ring, c, n, inward=not roof, m=bpy.data.materials["paint"], seed=40 + i, frac=0.75 if r < 1 else 0.55,
                   ang=(35, 75) if roof else (50, 85))
        attach(o, "A_hull")
    big = [(c, r) for c, n, r, t, d in holes if r > 1.0 and n[2] < 0.5]
    skip = [(Vector((c[0], -7.0, c[2])), r * 0.8) for c, r in big]
    skeleton(P, skip=skip, cargo=bool(big))

def break_wing(P, stage, landed):
    s = -1; yb = 9.05
    wing = bpy.data.objects["A_fstrut-1"]; bake(wing)
    tip = wing.copy(); tip.data = wing.data.copy(); tip.name = "A_fstrut-1_tip"; bpy.context.scene.collection.objects.link(tip)
    rr = random.Random(17)
    for o, clear_outer in ((wing, True), (tip, False)):
        bm = bmesh.new(); bm.from_mesh(o.data)
        r = bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, s * yb, 0), plane_no=(0, s, 0),
                                   clear_outer=clear_outer, clear_inner=not clear_outer)
        for v in [g for g in r['geom_cut'] if isinstance(g, bmesh.types.BMVert)]:
            v.co.y += s * rr.uniform(-0.3, 0.3) * (1 if clear_outer else -1)
        bm.to_mesh(o.data); bm.free()
    # hinge: the lower skin at the break
    st = a2.MOUNTS["A"]["f"]
    zl = wpt(st, s, yb, 0.4, -0.3)[2]
    hinge = Vector((0, s * yb, zl))
    H = bpy.data.objects["A_hull"].matrix_world
    movers = [tip] + [o for o in bpy.data.objects if o.name.startswith(("A_fpod-1", "A_fcheek-1", "A_fstrut-1_hub", "A_fstrut-1_collar",
                                                                       "A_fstrut-1_band", "ART_wtip", "ST_engA_fpod-1", "ART_podpetals"))]
    bpy.context.view_layer.update()
    Rm = Matrix.Translation(hinge) @ Matrix.Rotation(math.radians(-s * 16), 4, 'X') @ Matrix.Translation(-hinge)
    W = H @ Rm @ H.inverted()
    out = []
    # internals for the two halves (the tip ones turn with the tip)
    wing_inner(P, st, s, st[0][0] + 0.1, yb - 0.15, "ART_wroot", "A_fstrut-1")
    tips = wing_inner(P, st, s, yb + 0.15, st[-1][0] - 0.1, "ART_wtip", "A_fstrut-1")
    place_all()
    for o in movers + tips: o.matrix_world = W @ o.matrix_world
    # lines still bridging the gap, sagging
    for f, g, r, m in ((0.27, -0.1, 0.07, 'fuel'), (0.31, 0.12, 0.04, 'hyd'), (0.58, 0.0, 0.08, 'cable')):
        a = Vector(wpt(st, s, yb - 0.2, f, g)); b = Rm @ Vector(wpt(st, s, yb + 0.2, f, g))
        mid = (a + b) / 2 + Vector((0, 0, -0.35))
        o = pipe(f"ART_bridge{f}", [tuple(a), tuple(mid), tuple(b)], r, P[m]); attach(o, "A_hull"); out.append(o)
    fld(kind="scorch", c=(wpt(st, s, yb, 0.4, 0.0)), r=2.0)
    return out

def debris_door(parts, xy, yaw):
    """the torn-off gear door lying outer face up on the ground beside the leg (world coords)."""
    main = next(o for o in parts if o.name.endswith("doorout"))
    vs = [v.co for v in main.data.vertices]; c = sum(vs, Vector()) / len(vs)
    T = Matrix.Translation((xy[0], xy[1], 0.08)) @ Matrix.Rotation(math.radians(yaw), 4, 'Z') @ Matrix.Rotation(math.pi, 4, 'X') @ Matrix.Translation(-c)
    for o in parts: o.matrix_world = T

def debris_place(o, xy0, yaw=0.0, roll=0.0):
    """a part that came off on touchdown, lying flat on the ground (world coords)."""
    bpy.context.view_layer.update()
    me = o.data; me.transform(o.matrix_world); o.matrix_world = Matrix.Identity(4)
    vs = [v.co for v in me.vertices]; c = sum(vs, Vector()) / len(vs)
    # lay it flat: rotate so its thin axis is vertical (door plates are thin along their local z before rotation)
    me.transform(Matrix.Translation(-c))
    bb = [max(v.co[i] for v in me.vertices) - min(v.co[i] for v in me.vertices) for i in range(3)]
    thin = bb.index(min(bb))
    if thin == 1: me.transform(Matrix.Rotation(math.radians(90), 4, 'X'))
    elif thin == 0: me.transform(Matrix.Rotation(math.radians(90), 4, 'Y'))
    me.transform(Matrix.Rotation(math.radians(roll), 4, 'X'))
    zmin = min(v.co.z for v in me.vertices)
    o.matrix_world = Matrix.Translation((xy0[0], xy0[1], -zmin + 0.02)) @ Matrix.Rotation(math.radians(yaw), 4, 'Z') @ Matrix.Rotation(math.radians(4), 4, 'Y')

# ---------------------------------------------------------------- whole pass
def apply(livery="factory", stage=0, landed=True, glow=0.0, xray=False):
    """call after a2.build(...). Adds structure, engine + cockpit art, stencils, damage, then the livery materials."""
    P = kit.palette(); P.update(mats()); P['paint'] = bpy.data.materials["paint"]; P['olive'] = bpy.data.materials["olive"]
    P['gun'] = bpy.data.materials["gun"]; P['fan'] = bpy.data.materials["fanmetal"]
    art_look.FIELDS.clear()
    for s in (-1, 1):
        engine_art(P, "A_fpod", s, a2.FPOD); engine_art(P, "A_rpod", s, a2.RPOD)
    cockpit(P)
    livery_parts(P, livery)
    if xray or stage < 2:
        skeleton(P, cargo=xray)
    for s in (-1, 1):
        for nm, st in (("A_fstrut", a2.MOUNTS["A"]["f"]), ("A_rstrut", a2.MOUNTS["A"]["r"])):
            if stage >= 3 and nm == "A_fstrut" and s == -1: continue
            wing_inner(P, st, s, st[0][0] + 0.1, st[-1][0] - 0.1, f"ART_w{nm}{s}", f"{nm}{s}")
    place_all()
    out = damage(P, stage, landed)
    place_all()
    if stage == 0: art_look.glass_mat()
    art_look.apply_livery(livery)
    g = bpy.data.materials["nozglow"].node_tree.nodes["Principled BSDF"]; g.inputs["Emission Strength"].default_value = glow
    if xray:
        skins = ("A_hull", "A_nose", "A_tier", "A_spine", "A_chpanel", "A_sidepl", "A_seam", "A_bay", "A_fuelbay", "A_fspon", "A_rspon",
                 "A_fstrut", "A_rstrut", "A_fpod", "A_rpod", "A_fcheek", "A_rcheek", "A_win", "A_lockhump", "A_noseplate", "ST_", "ART_patch")
        keep = ("_core", "_fan", "_spinner", "_blades", "_nozzle", "_turb", "_noglow", "_vanes", "_lip")
        for o in bpy.data.objects:
            if o.name.startswith(skins) and not any(k in o.name for k in keep) and not o.name.startswith("ART_w"):
                o.hide_render = True
    return out
