# Brask A "Strider" round 2: heavy folding legs (pose 0 = down, 1 = stowed), pilot-sized canopy, hull raised 1.6 m.
import math
from mathutils import Vector, Matrix
from kit import *
from kit import _obj
import bmesh
import bpy

LIFT = 2.4

def lift_all(objs, dz):
    for o in objs:
        o.location.z += dz

def strip(name, secs, m):
    """open loft (no caps, ring not closed): secs = [(x, [(y,z)...])]"""
    bm = bmesh.new(); rings = [[bm.verts.new((x, y, z)) for y, z in pts] for x, pts in secs]
    for a, b in zip(rings, rings[1:]):
        for i in range(len(a) - 1):
            bm.faces.new((a[i], a[i + 1], b[i + 1], b[i]))
    return _obj(name, bm, m, 0.0)

def gear_pod(name, yc, s, xs, top, wt, zm, wm, zb, wb, P):
    """faired armoured gear pod: chamfered six-sided section, tapered ends (xs = [(x, scale)]).
    The belly between the two door hinges is a dark well liner (seen when the doors open)."""
    secs = []
    for x, k in xs:
        zt = top; zbb = zb + (1 - k) * (top - zb) * 0.9
        zmm = zbb + (zm - zb) / (top - zb) * (zt - zbb)
        pts = [(wt * k, zt), (wm * k, zmm), (wb * k, zbb), (-wb * k, zbb), (-wm * k, zmm), (-wt * k, zt)]
        secs.append((x, [(yc + s * y, z) for y, z in (pts if s > 0 else [(-a, b) for a, b in reversed(pts)])]))
    loft(name, secs, P['hull'], 0.12)
    x0, x1 = xs[1][0], xs[2][0]
    xa, xb = min(x0, x1) + 0.1, max(x0, x1) - 0.1
    box(name + "_well", ((xa + xb) / 2, yc, zb - 0.02), (xb - xa, 2 * wb - 0.08, 0.02), P['dark'], 0.0)
    for i in range(1, 5):
        xr = xa + (xb - xa) * i / 5
        box(name + f"_rib{i}", (xr, yc, zb - 0.035), (0.14, 2 * wb - 0.2, 0.02), P['steel'], 0.0)
    # small armour cheek plate + latch on the outer face
    box(name + "_latch", ((xa + xb) / 2, yc + s * (wm + 0.02), zm), (0.9, 0.12, 0.3), P['orange'], 0.02)
    BAYS.append((name, xa, xb, yc, zb, wb, s))

BAYS = []
CUTS = []

def gear_bay(name, xa, xb, yc, zb, wb, ztop, s, P):
    """a real well cut into the fuselage (boolean), lined dark, closed by two flush clamshell doors."""
    name = f"{name}{s}"
    c = box(name + "_cut", ((xa + xb) / 2, yc, (zb - 0.6 + ztop) / 2), (xb - xa, 2 * wb, ztop - zb + 0.6), P['dark'], 0.0)
    c.hide_render = True; c.display_type = 'WIRE'
    CUTS.append(c)
    BAYS.append((name, xa, xb, yc, zb, wb, s))

def cut_bays(objs):
    for c in CUTS:
        lo = Vector((min(v.co.x for v in c.data.vertices), min(v.co.y for v in c.data.vertices), min(v.co.z for v in c.data.vertices)))
        hi = Vector((max(v.co.x for v in c.data.vertices), max(v.co.y for v in c.data.vertices), max(v.co.z for v in c.data.vertices)))
        for o in objs:
            if o.type != 'MESH' or o in CUTS or o.name.endswith("_cut"): continue
            vs = [o.matrix_world @ v.co for v in o.data.vertices]
            if not vs: continue
            if (min(v.x for v in vs) > hi.x or max(v.x for v in vs) < lo.x or min(v.y for v in vs) > hi.y or
                    max(v.y for v in vs) < lo.y or min(v.z for v in vs) > hi.z or max(v.z for v in vs) < lo.z): continue
            m = o.modifiers.new("bay", 'BOOLEAN'); m.operation = 'DIFFERENCE'; m.solver = 'EXACT'; m.object = c
            try: m.material_mode = 'TRANSFER'
            except Exception: pass

def bay_doors(P, open_, dz, M):
    """two clamshell doors per bay: inner door swings to 95 deg (hangs straight down),
    outer door to 125 deg (angles out, clear of the splayed leg)."""
    t = open_ * open_ * (3 - 2 * open_)
    out = []
    for name, xa, xb, yc, zb, wb, s in BAYS:
        for kind, hinge_y, side, amax in (("in", yc - s * wb, s, 95), ("out", yc + s * wb, -s, 155)):
            ang = math.radians(amax) * t
            xc, L = (xa + xb) / 2, xb - xa
            parts = [box(f"{name}_door{kind}", (xc, side * wb / 2, -0.06), (L, wb - 0.02, 0.12), P['plate'], 0.03),
                     box(f"{name}_door{kind}_pn", (xc, side * wb / 2, -0.13), (L - 0.6, wb - 0.45, 0.03), P['hull'], 0.01),
                     box(f"{name}_door{kind}_lt", (xc, side * (wb - 0.2), -0.13), (0.7, 0.14, 0.05), P['orange'], 0.01)]
            for o in parts:
                o.location = (0, hinge_y, zb + dz)
                o.rotation_euler = (-side * ang, 0, 0)
            out += parts
    if M is not None:
        bpy.context.view_layer.update()
        for o in out: o.matrix_world = M @ o.matrix_world
    return out

def _ring_at(secs, x):
    """nose ring (right half path from the top centre down the side) at x, linear between loft sections."""
    for (x0, r0), (x1, r1) in zip(secs, secs[1:]):
        if x0 <= x <= x1:
            t = (x - x0) / (x1 - x0)
            ring = [(a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t) for a, b in zip(r0, r1)]
            break
    half = ring[:4]                      # top, shoulder, mid, lower side (right)
    return [(0.0, half[0][1])] + half

def _cut(path, z):
    """arc-length position where the descending path crosses height z (None if never)."""
    s = 0.0
    for (y0, z0), (y1, z1) in zip(path, path[1:]):
        L = math.hypot(y1 - y0, z1 - z0)
        if (z0 - z) * (z1 - z) <= 0 and z0 != z1:
            return s + L * (z0 - z) / (z0 - z1)
        s += L
    return None

def _at(path, sp):
    s = 0.0
    for (y0, z0), (y1, z1) in zip(path, path[1:]):
        L = math.hypot(y1 - y0, z1 - z0)
        if sp <= s + L or (y1, z1) == path[-1]:
            t = 0 if L == 0 else min(1, max(0, (sp - s) / L))
            y, z = y0 + (y1 - y0) * t, z0 + (z1 - z0) * t
            ny, nz = (z0 - z1), (y1 - y0)          # outward normal of a path running out and down
            n = math.hypot(ny, nz) or 1
            return y, z, ny / n, nz / n
        s += L

class _Frames:
    """collects many thin frame bars into ONE mesh (fast to render and ink)."""
    def __init__(self): self.bm = bmesh.new()
    def bar(self, p1, p2, w):
        p1, p2 = Vector(p1), Vector(p2); d = p2 - p1; L = d.length
        if L < 1e-4: return
        r = bmesh.ops.create_cube(self.bm, size=1.0)
        vs = r['verts']
        bmesh.ops.scale(self.bm, vec=(L + w * 0.6, w, w), verts=vs)
        bmesh.ops.transform(self.bm, matrix=d.to_track_quat('X', 'Z').to_matrix().to_4x4(), verts=vs)
        bmesh.ops.translate(self.bm, vec=(p1 + p2) / 2, verts=vs)
    def done(self, name, m): return _obj(name, self.bm, m, 0.0)

def window_band(secs, P, x0=23.5, x1=28.45, zl=(6.3, 5.45), zu=(7.2, 6.62), off=0.035, nx=40, ns=9):
    """flush panoramic window band on the nose: everything between two sloping lines (like an airliner
    flight deck), wrapping across the top only where the nose roof dips into the band (front windscreen).
    Thin dark frames: band edges, a few mullions and the centre post."""
    win = mat("window", (0.10, 0.14, 0.17), 0.12)
    rows = []
    for i in range(nx + 1):
        x = x0 + (x1 - x0) * i / nx; t = (x - x0) / (x1 - x0)
        lo, hi = zl[0] + (zl[1] - zl[0]) * t, zu[0] + (zu[1] - zu[0]) * t
        path = _ring_at(secs, x)
        s_lo = _cut(path, lo); s_hi = _cut(path, hi) or 0.0
        if path[0][1] <= hi: s_hi = 0.0
        rows.append((x, [_at(path, s_hi + (s_lo - s_hi) * j / ns) for j in range(ns + 1)]))
    FR = _Frames()
    for side in (1, -1):
        bm = bmesh.new()
        grid = [[bm.verts.new((x, side * (y + ny * off), z + nz * off)) for y, z, ny, nz in pts] for x, pts in rows]
        for a, b in zip(grid, grid[1:]):
            for j in range(ns):
                f = (a[j], b[j], b[j + 1], a[j + 1]) if side > 0 else (a[j], a[j + 1], b[j + 1], b[j])
                bm.faces.new(f)
        _obj(f"A_win{side}", bm, win, 0.0, smooth=True)
        fo = off + 0.04
        def pt(x, p): y, z, ny, nz = p; return Vector((x, side * (y + ny * fo), z + nz * fo))
        fw = 0.07
        # band edges
        for k, (xa, pa) in enumerate(rows[:-1]):
            xb, pb = rows[k + 1]
            for j in (0, ns):
                if j == 0 and pa[0][0] < 0.02 and pb[0][0] < 0.02: continue   # centre handled below
                FR.bar(pt(xa, pa[j]), pt(xb, pb[j]), fw)
        # mullions (aft edge, three posts, front edge)
        for x in (x0, 24.9, 26.2, 27.4, x1):
            k = min(range(len(rows)), key=lambda i: abs(rows[i][0] - x)); xr, pr = rows[k]
            for j in range(ns):
                FR.bar(pt(xr, pr[j]), pt(xr, pr[j + 1]), fw)
    # centre post where the band crosses the roof
    cen = [(x, p[0]) for x, p in rows if p[0][0] < 0.02]
    for (xa, pa), (xb, pb) in zip(cen, cen[1:]):
        FR.bar(Vector((xa, 0, pa[1] + off + 0.04)), Vector((xb, 0, pb[1] + off + 0.04)), fw)
    # overhead hatch window above the two seats (flush, thin frame, small hinge block)
    def topz(x):
        for (xa, ra), (xb, rb) in zip(secs, secs[1:]):
            if xa <= x <= xb: return ra[0][1] + (rb[0][1] - ra[0][1]) * (x - xa) / (xb - xa)
    hx0, hx1, hw = 23.9, 25.1, 0.55
    bm = bmesh.new()
    vs = [bm.verts.new((x, y, topz(x) + 0.03)) for x, y in ((hx0, -hw), (hx1, -hw), (hx1, hw), (hx0, hw))]
    bm.faces.new(vs); _obj("A_hatchwin", bm, win, 0.0)
    corners = [Vector((x, y, topz(x) + 0.07)) for x, y in ((hx0, -hw), (hx1, -hw), (hx1, hw), (hx0, hw))]
    for k in range(4):
        FR.bar(corners[k], corners[(k + 1) % 4], 0.09)
    FR.done("A_winframes", P['dark'])
    box("A_hatchhinge", (hx0 - 0.08, 0, topz(hx0) + 0.08), (0.14, 0.7, 0.1), P['steel'], 0.01)

# ---------------------------------------------------------------- round 9 hull ("Match this ship", 2026-12-11)
# stockier faceted body, flat roof with an olive spine, four armoured engine pods (front pods on shoulder arms
# over the front legs, rear pods high on short pylons over the rear legs), side blisters, gunmetal underside.
HULL_SECS = [
    (-23.6, prof(4.0, 9.6, 6.2, 8.4, 6.2, 3.6, 4.0, 2.2)),
    (-20.0, prof(4.4, 9.9, 6.6, 8.6, 6.6, 3.4, 4.3, 1.8, 0.1)),
    (4.0, prof(4.4, 9.9, 6.6, 8.6, 6.6, 3.4, 4.3, 1.8, 0.1)),
    (10.0, prof(4.2, 9.8, 6.4, 8.4, 6.4, 3.4, 4.1, 1.9, 0.1)),
    (14.0, prof(3.8, 9.5, 5.9, 8.1, 5.9, 3.5, 3.6, 2.0, 0.1))]
NOSE_SECS = [
    (14.0, prof(3.8, 9.5, 5.9, 8.1, 5.9, 3.5, 3.6, 2.0, 0.1)),
    (18.0, prof(3.4, 9.1, 5.2, 7.7, 5.2, 3.6, 3.2, 2.2, 0.1)),
    (21.5, prof(2.9, 8.5, 4.5, 7.1, 4.5, 3.7, 2.8, 2.5, 0.05)),
    (22.4, prof(2.8, 8.35, 4.3, 7.0, 4.3, 3.75, 2.7, 2.6, 0.05)),
    (23.6, prof(2.5, 8.0, 3.9, 6.75, 3.9, 3.8, 2.4, 2.8)),
    (25.8, prof(2.1, 7.5, 3.3, 6.35, 3.3, 4.0, 2.0, 3.1)),
    (27.6, prof(1.6, 6.9, 2.6, 5.95, 2.6, 4.2, 1.5, 3.4)),
    (28.9, prof(1.0, 6.3, 1.7, 5.6, 1.7, 4.4, 1.0, 3.7))]
ALL_SECS = HULL_SECS[:-1] + NOSE_SECS

def underpaint(o, P, k=-0.25):
    """two-tone: faces facing down (lower chamfers, belly) get the gunmetal underside."""
    me = o.data
    if P['gun'] not in list(me.materials): me.materials.append(P['gun'])
    gi = list(me.materials).index(P['gun'])
    for f in me.polygons:
        if f.normal.z < k: f.material_index = gi

def pod_ring(yc, zc, w, h, k=1.0, zs=0.0):
    """faceted armour pod section (8 points) centred at (yc, zc); k scales it, zs shifts it up/down."""
    W, H = w * k, h * k; z = zc + zs
    return [(yc + W * 0.62, z + H), (yc + W, z + H * 0.55), (yc + W, z - H * 0.5), (yc + W * 0.7, z - H),
            (yc - W * 0.7, z - H), (yc - W, z - H * 0.5), (yc - W, z + H * 0.55), (yc - W * 0.62, z + H)]

def engine_pod(name, s, xs, yc, zc, w, h, P, fin=False):
    """armoured engine pod: off-white faceted housing (olive top panel), dark intake, twin round nozzles aft."""
    secs = [(x, pod_ring(s * yc, zc, w, h, k, zs)) for x, k, zs in xs]
    o = loft(name, secs, P['paint'], 0.14); underpaint(o, P)
    x_back, x_front = xs[0][0], xs[-1][0]
    xa, xb = xs[1][0] + 0.6, xs[-2][0] - 0.6
    loft(name + "_top", [(xa, pod_ring(s * yc, zc + h + 0.05, w * 0.55, 0.14)), (xb, pod_ring(s * yc, zc + h + 0.05, w * 0.55, 0.14))], P['olive'], 0.04)
    box(name + "_intake", (x_front + 0.05, s * yc, zc + h * 0.15), (0.2, w * 1.0, h * 0.8), P['dark'], 0.05)
    for zz in (zc + h * 0.42, zc - h * 0.42):
        _cyl(name + f"_noz{zz:.1f}", Vector((x_back - 0.55, s * yc, zz)), (1, 0, 0), h * 0.44, 1.2, P['steel'], 16)
        _cyl(name + f"_nozin{zz:.1f}", Vector((x_back - 1.0, s * yc, zz)), (1, 0, 0), h * 0.32, 0.4, P['dark'], 16)
    # panel seams + orange latch tabs
    for x in (xa + (xb - xa) * 0.33, xa + (xb - xa) * 0.66):
        box(name + f"_seam{x:.1f}", (x, s * (yc + w + 0.02), zc), (0.08, 0.06, h * 1.6), P['dark'], 0.0)
    box(name + "_tab", (xa + 0.8, s * (yc + w + 0.04), zc + h * 0.5), (0.5, 0.08, 0.22), P['orange'], 0.01)
    if fin:
        fin_(name + "_fin", s, x_back + 0.4, x_back + 5.2, yc + w * 0.55, zc + h, P)
    return o

def fin_(name, s, x0, x1, y, z, P):
    bm = bmesh.new()
    pts = [(x0, z - 0.1), (x1, z - 0.1), (x1 - 1.2, z + 1.2), (x0 + 0.9, z + 3.2), (x0, z + 3.2)]
    t = 0.32
    lean = math.tan(math.radians(12))   # canted outward
    a = [bm.verts.new((x, s * (y - t / 2 + (zz - z) * lean), zz)) for x, zz in pts]
    b = [bm.verts.new((x, s * (y + t / 2 + (zz - z) * lean), zz)) for x, zz in pts]
    n = len(pts)
    for i in range(n):
        j = (i + 1) % n; bm.faces.new((a[i], a[j], b[j], b[i]))
    bm.faces.new(list(reversed(a))); bm.faces.new(b)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return _obj(name, bm, P['paint'], 0.06)

def cheek(name, s, x0, x1, y, z0, z1, P):
    """big outer armour plate on a pod (reads as a shield): chamfered ends, leans in at the top."""
    th = 0.34
    def sec(k):
        return [(s * (y - 0.25), z1 - 0.3 * k), (s * (y + th - 0.25), z1 - 0.3 * k), (s * (y + th), z0 + 0.6 * k), (s * y, z0 + 0.6 * k)]
    secs = [(x0, sec(1.6)), (x0 + 0.8, sec(0)), (x1 - 0.8, sec(0)), (x1, sec(1.6))]
    if s < 0: secs = [(x, list(reversed(r))) for x, r in secs]
    o = loft(name, secs, P['paint'], 0.06); underpaint(o, P, -0.6)
    box(name + "_tab", (x0 + 1.2, s * (y + th + 0.02), z1 - 1.0), (0.5, 0.06, 0.2), P['orange'], 0.01)
    return o

def chamfer_box(name, x0, x1, y0, y1, z0, z1, m, c=0.45, bevel=0.08):
    """box with chamfered outer top/bottom edges (y1 = outer face)."""
    sgn = 1 if y1 > y0 else -1
    sec = [(y0, z0), (y1 - sgn * c, z0), (y1, z0 + c), (y1, z1 - c), (y1 - sgn * c, z1), (y0, z1)]
    if sgn < 0: sec = list(reversed(sec))
    return loft(name, [(x0, sec), (x1, sec)], m, bevel)

def body(P):
    """everything except the legs, built at the old height; caller lifts it by LIFT."""
    BAYS.clear(); CUTS.clear()
    P.setdefault('paint', mat("paint", (0.78, 0.77, 0.72))); P.setdefault('olive', mat("olive", (0.37, 0.39, 0.28)))
    P.setdefault('gun', mat("gun", (0.30, 0.31, 0.33)))
    before = set(bpy.data.objects)
    hull = loft("A_hull", HULL_SECS, P['paint'], 0.15); underpaint(hull, P)
    nose = loft("A_nose", NOSE_SECS, P['paint'], 0.12); underpaint(nose, P)
    window_band(NOSE_SECS, P)
    # pilots for scale (seated, eye ~1.2 m over the floor)
    for s in (-1, 1):
        box(f"A_seat{s}", (24.3, s * 0.85, 5.8), (0.8, 0.7, 1.0), P['dark'], 0.05)
        box(f"A_pilot{s}", (24.6, s * 0.85, 6.3), (0.4, 0.5, 0.7), P['cowl'], 0.05)
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.15, location=(24.7, s * 0.85, 6.8), segments=10, ring_count=6)
        bpy.context.object.data.materials.append(P['cowl'])
    box("A_console", (26.2, 0, 6.0), (0.7, 2.4, 0.5), P['dark'], 0.05)
    # olive armour spine on the flat roof, in three staggered plates, plus olive panels on the upper chamfers
    for i, (xa, xb, w) in enumerate(((-20.6, -9.0, 3.2), (-8.6, 4.6, 3.4), (5.0, 12.2, 3.1))):
        z = 10.5
        sec = [(w, z), (w - 0.45, z + 0.4), (-(w - 0.45), z + 0.4), (-w, z)]
        loft(f"A_spine{i}", [(xa, [(y * 0.8, zz) for y, zz in sec]), (xa + 1.0, sec), (xb - 1.0, sec), (xb, [(y * 0.8, zz) for y, zz in sec])], P['olive'], 0.06)
    for s in (-1, 1):
        for j, (xa, xb) in enumerate(((-19.5, -12.0), (-2.0, 3.0), (8.0, 12.5))):
            # thin plate laid on the upper chamfer (4.4, 9.9) -> (6.6, 8.6), offset out a little
            def ch(f, o=0.07): return (s * (4.4 + 2.2 * f + o * 0.5), 9.9 - 1.3 * f + o * 0.85)
            sec = [ch(0.12), ch(0.88), ch(0.88, 0.2), ch(0.12, 0.2)]
            if s < 0: sec = list(reversed(sec))
            loft(f"A_chpanel{s}{j}", [(xa, sec), (xb, sec)], P['olive'], 0.02)
        # side armour: big panels on the vertical side with seams, orange tabs
        for j, (xa, xb) in enumerate(((-21.5, -16.5), (1.6, 4.8), (13.6, 16.4))):
            box(f"A_sidepl{s}{j}", ((xa + xb) / 2, s * 6.68, 6.0), (xb - xa, 0.12, 2.6), P['paint'], 0.04)
            box(f"A_sidetab{s}{j}", (xa + 0.6, s * 6.76, 7.0), (0.45, 0.06, 0.2), P['orange'], 0.01)
        for x in (-12.5, -7.0, 2.8, 8.6, 17.0):
            box(f"A_seam{s}{x}", (x, s * 6.63, 6.0), (0.07, 0.06, 4.8), P['dark'], 0.0)
        # side bays (off the galley, lockable doors) as armoured blisters on the upper sides
        chamfer_box(f"A_bay{s}", -13.2, 1.2, s * 6.0, s * 8.6, 5.0, 8.7, P['paint'], 0.5)
        box(f"A_baydoor{s}", (-5.5, s * 8.62, 6.6), (3.0, 0.08, 2.4), P['olive'], 0.02)
        box(f"A_baylatch{s}", (-3.8, s * 8.68, 6.9), (0.5, 0.06, 0.2), P['orange'], 0.01)
        # fuel + quantum drive bays: low rear blisters under the side bays (gunmetal)
        chamfer_box(f"A_fuelbay{s}", -15.8, -7.4, s * 5.8, s * 8.8, 2.3, 5.0, P['gun'], 0.5)
        # front shoulder arm carrying the front pod (shield generators inside)
        chamfer_box(f"A_arm{s}", 5.6, 13.0, s * 5.8, s * 8.8, 4.2, 7.6, P['paint'], 0.5)
        box(f"A_armtop{s}", (9.3, s * 7.3, 7.65), (6.6, 2.0, 0.12), P['olive'], 0.02)
        # front pod: engine + front leg well in its belly
        engine_pod(f"A_fpod{s}", s, [(4.6, 0.9, 0.0), (5.5, 1.0, 0.0), (13.8, 1.0, 0.0), (15.2, 0.66, 0.4)], FY, 5.2, 2.0, 3.45, P)
        cheek(f"A_fcheek{s}", s, 6.0, 13.6, FY + 2.05, 2.0, 7.9, P)
        gear_bay("A_fbay", 6.4, 12.9, s * FY, 1.75, 1.55, 4.75, s, P)
        # rear pylon + rear pod (high on the stern quarters), rear leg well in its belly, canted fin on top
        chamfer_box(f"A_pylon{s}", -24.2, -16.2, s * 5.8, s * 9.6, 6.0, 8.6, P['paint'], 0.5)
        engine_pod(f"A_rpod{s}", s, [(-27.4, 0.9, 0.0), (-26.4, 1.0, 0.0), (-15.4, 1.0, 0.0), (-14.0, 0.66, 0.35)], RY, 7.0, 2.25, 2.75, P, fin=True)
        cheek(f"A_rcheek{s}", s, -25.6, -15.6, RY + 2.3, 4.4, 9.2, P)
        gear_bay("A_rbay", -24.0, -15.45, s * RY, 4.25, 1.95, 7.5, s, P)
        box(f"A_rcs_t{s}", (-23.3, s * 5.0, 9.2), (0.9, 0.6, 0.5), P['dark'], 0.05)
        box(f"A_lamp{s}", (27.2, s * 1.85, 4.25), (0.4, 0.5, 0.25), P['frame'], 0.03)
        box(f"A_noseplate{s}", (20.5, s * 4.5, 6.0), (4.0, 0.1, 1.4), P['olive'], 0.02)
    # second armour tier on the roof (stepped, like layered plating), the spine plates sit on it
    tier = [(4.7, 9.7), (4.1, 10.6), (-4.1, 10.6), (-4.7, 9.7)]
    loft("A_tier", [(-21.6, [(y * 0.85, z) for y, z in tier]), (-20.4, tier), (12.4, tier), (14.2, [(y * 0.7, z - 0.2 * (z > 10)) for y, z in tier])], P['paint'], 0.1)
    box("A_mast", (2.0, 2.2, 11.2), (1.8, 1.4, 0.9), P['dark'], 0.15)
    beam("A_antenna", (1.4, 2.4, 11.6), (-0.6, 2.4, 13.0), 0.12, 0.12, P['frame'])
    for s in (-1, 1):
        box(f"A_vent{s}", (-14, s * 3.3, 10.65), (3.0, 0.9, 0.25), P['dark'], 0.05)
    # armoured airlock housing on the roof: the lift shaft ends in an airlock chamber under the docking collar
    loft("A_lockhump", [
        (14.3, [(1.1, 9.0), (1.0, 10.1), (-1.0, 10.1), (-1.1, 9.0)]),
        (15.0, [(2.1, 9.0), (1.85, 11.0), (-1.85, 11.0), (-2.1, 9.0)]),
        (18.0, [(2.1, 9.0), (1.85, 11.0), (-1.85, 11.0), (-2.1, 9.0)]),
        (18.9, [(1.2, 9.0), (1.0, 10.3), (-1.0, 10.3), (-1.2, 9.0)])], P['paint'], 0.1)
    from concepts import collar
    collar(P, 16.5, 11.0)
    box("A_sterndoor", (-23.62, 0, 4.6), (0.2, 6.6, 4.6), P['gun'], 0.05)
    objs = [o for o in bpy.data.objects if o not in before]
    bpy.context.view_layer.update()
    cut_bays(objs)
    return objs

# ------------------------------------------------------------------ legs
def _cyl(name, c, axis, r, L, m, n=12):
    bpy.ops.mesh.primitive_cylinder_add(vertices=n, radius=r, depth=L, location=c)
    o = bpy.context.object; o.name = name; o.data.materials.append(m)
    o.rotation_mode = 'QUATERNION'; o.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(Vector(axis))
    b = o.modifiers.new("bev", 'BEVEL'); b.width = min(0.06, r * 0.2); b.segments = 1; b.limit_method = 'ANGLE'
    return o

def _ease(t):
    return t * t * (3 - 2 * t)

def ik2(h, a, L1, L2, f):
    """knee position for a two-link leg from hip h to ankle a, knee bending toward horizontal direction f."""
    d = a - h; D = min(d.length, L1 + L2 - 1e-3)
    x = (L1 * L1 - L2 * L2 + D * D) / (2 * D); y = math.sqrt(max(L1 * L1 - x * x, 0))
    u = d.normalized(); side = f - u * f.dot(u)
    side = side.normalized() if side.length > 1e-6 else Vector((0, 0, 1))
    return h + u * x + side * y

def heavy_leg(name, hip, f, out, L1, L2, pad, pose, P, ground=0.0, w=1.0, comp=0.0, reach=1.8, fold=95.0, M3=None):
    """Heavy folding leg. f = fold direction (unit x), out = lateral step outward when down.
    pose 0: down on the ground (ankle at ground + pad height), 1: folded into the pod above.
    Pad stays level (parallel linkage), so stowed it closes the pod's belly."""
    hip = Vector(hip); f = Vector(f); outv = Vector((0, out, 0))
    t = _ease(min(max(pose, 0), 1))
    ph = pad[2]
    # down pose by IK
    a_dn = Vector((hip.x - f.x * reach, hip.y, ground + ph + 0.35 + comp)) + outv
    k_dn = ik2(hip, a_dn, L1, L2, f)
    # stowed pose: thigh along f, shin back under it
    k_up = hip + f * L1 + Vector((0, 0, -0.15))
    b = math.radians(fold)
    a_up = k_up + (-f) * (L2 * math.sin(b)) + Vector((0, 0, -L2 * math.cos(b)))
    # blend in angle space (thigh swing about the hip, shin about the knee) for a believable arc
    def ang(v, ff): return math.atan2(v.dot(ff), -v.z)
    def dirv(th, ff, lat=0.0): return (ff * math.sin(th) + Vector((0, 0, -math.cos(th)))) + Vector((0, lat, 0))
    th_dn, th_up = ang(k_dn - hip, f), ang(k_up - hip, f)
    sh_dn, sh_up = ang(a_dn - k_dn, f), ang(a_up - k_up, f)
    # thigh swings first, shin folds a beat later (feels mechanical, not a morph)
    t1 = _ease(min(1, t * 1.35)); t2 = _ease(max(0, (t - 0.25) / 0.75))
    # splay outward only once the leg is clear of the bay (no sideways sweep inside the well)
    sp = 1 - _ease(min(1.0, t / 0.4))
    lat_k = 0.0; lat_a = (a_dn.y - hip.y) * sp   # thigh stays in the bay's plane; only the shin splays
    # links keep their true length: the sideways splay eats into the length seen in the x-z plane
    knee = hip + dirv(th_dn + (th_up - th_dn) * t1, f).normalized() * math.sqrt(max(L1 * L1 - lat_k * lat_k, 0.01)); knee.y = hip.y + lat_k
    l2 = math.sqrt(max(L2 * L2 - (lat_a - lat_k) ** 2, 0.01))
    ankle = knee + dirv(sh_dn + (sh_up - sh_dn) * t2, f).normalized() * l2; ankle.y = hip.y + lat_a
    # parts
    W = w
    _cyl(name + "_hipj", hip, (0, 1, 0), 0.85 * W, 1.9 * W, P['steel'])
    beam(name + "_thigh", hip, knee, 1.25 * W, 1.6 * W, P['plate'], 0.14, )
    beam(name + "_thighplate", hip + (knee - hip) * 0.15 + Vector((0, 0, 0)), hip + (knee - hip) * 0.85, 0.9 * W, 1.75 * W, P['hull'], 0.1)
    _cyl(name + "_kneej", knee, (0, 1, 0), 0.75 * W, 1.7 * W, P['steel'])
    # oleo shock: fat sleeve + chrome rod
    sl_end = knee + (ankle - knee) * 0.58
    beam(name + "_sleeve", knee, sl_end, 1.05 * W, 1.05 * W, P['dark'], 0.1)
    beam(name + "_rod", sl_end, ankle, 0.55 * W, 0.55 * W, P['frame'], 0.04)
    _cyl(name + "_anklej", ankle, (0, 1, 0), 0.5 * W, 1.3 * W, P['steel'])
    kd = (knee - hip).normalized()
    box_at = knee + kd * 0.35 * W
    beam(name + "_kneecap", knee - kd * 0.6 * W, box_at, 1.0 * W, 1.9 * W, P['plate'], 0.12)
    sd = (ankle - knee).normalized()
    beam(name + "_shinguard", knee + sd * 0.5 * W + f * (-0.0), knee + sd * (ankle - knee).length * 0.55, 1.2 * W, 0.5 * W, P['hull'], 0.08)
    # hydraulic ram from the pod roof (ahead of the hip, against the fold) to mid-thigh
    anchor = hip + (-f) * 1.1 * W + Vector((0, 0, 0.45))
    mid = hip + (knee - hip) * 0.55
    m2 = anchor + (mid - anchor) * 0.5
    beam(name + "_ramA", anchor, m2, 0.42 * W, 0.42 * W, P['steel'], 0.03)
    beam(name + "_ramB", m2, mid, 0.26 * W, 0.26 * W, P['frame'], 0.02)
    # second ram thigh -> shin (folds the knee)
    t_a = hip + (knee - hip) * 0.3 + Vector((0, 0.55 * W * (1 if out >= 0 else -1), 0))
    s_b = knee + (ankle - knee) * 0.4 + Vector((0, 0.55 * W * (1 if out >= 0 else -1), 0))
    beam(name + "_ram2", t_a, s_b, 0.24 * W, 0.24 * W, P['frame'], 0.02)
    # big level foot pad with toe plates (level at all times)
    pc = ankle + Vector((0, 0, -0.35 - ph / 2))
    box(name + "_pad", pc, pad, P['dark'], 0.12)
    box(name + "_padtop", pc + Vector((0, 0, ph * 0.5 + 0.12)), (pad[0] * 0.55, pad[1] * 0.55, 0.3), P['steel'], 0.06)
    for k in (-1, 1):
        box(name + f"_toe{k}", pc + Vector((k * pad[0] * 0.5, 0, -ph * 0.15)), (0.5, pad[1] * 0.92, ph * 0.7), P['plate'], 0.08)
    box(name + "_chev", pc + Vector((pad[0] * 0.2, 0, ph * 0.52)), (0.35, pad[1] * 0.4, 0.05), P['orange'], 0.01)
    return ankle

FY, RY = 10.5, 11.5   # leg hip lines (|y|): under the front and rear pods
KNEEL_F, KNEEL_R = 2.6, 2.6   # level kneel   # how far the front / rear hips drop when kneeling (m)
HIP_F, HIP_R = 10.8, -21.4

def kneel_matrix(k):
    """tail-down kneel: front hips drop KNEEL_F*k, rear hips KNEEL_R*k (a small nose-up pitch)."""
    df, dr = KNEEL_F * k, KNEEL_R * k
    th = math.atan2(dr - df, HIP_F - HIP_R)
    piv = Vector((HIP_F, 0, 0))
    return Matrix.Translation((0, 0, -df)) @ Matrix.Translation(piv) @ Matrix.Rotation(-th, 4, 'Y') @ Matrix.Translation(-piv)

def legs(P, pose, z0, comp=0.0, M=None):
    """all gear; z0 = how high the ship sits above its landed height (hover)."""
    L = LIFT + z0
    M = M or Matrix.Identity(4)
    for s in (-1, 1):
        heavy_leg(f"LEG_f{s}", M @ Vector((10.8, s * FY, 3.35 + L)), (-1, 0, 0), s * 0.6, 3.0, 2.9, (3.4, 2.6, 0.7), pose, P, w=1.3, comp=comp, reach=1.3)
        heavy_leg(f"LEG_r{s}", M @ Vector((-21.4, s * RY, 6.0 + L)), (1, 0, 0), s * 0.9, 4.6, 4.4, (4.6, 3.4, 0.85), pose, P, w=1.65, comp=comp, reach=1.6)

def ramp(P, pose, z0, M=None):
    """two-part ramp: main leaf + toe; closed it stands up and seals the stern.
    Open angle: 30 deg + toe when standing; when the ship kneels the leaf alone reaches the ground (gentler slope)."""
    L = LIFT + z0
    M = M or Matrix.Identity(4)
    top = M @ Vector((-23.6, 0, 2.4 + L))
    open_ = max(0.0, 1 - pose * 1.5)
    if open_ < 0.02:
        beam("RAMP_a", top, top + M.to_3x3() @ Vector((0, 0, 4.4)), 6.4, 0.4, P['plate'], 0.06); return
    tgt = 30.0 if z0 > 0.05 else min(30.0, math.degrees(math.asin(min(1.0, max(0.0, top.z - 0.32) / 7.0))))
    a = math.radians(90 - (90 - tgt) * open_)
    end1 = top + Vector((-math.cos(a), 0, -math.sin(a))) * 7.0
    beam("RAMP_a", top, end1, 6.4, 0.4, P['plate'], 0.06)
    if end1.z < 0.6:   # leaf on the ground: toe lies flat as a lip
        toe_end = end1 + Vector((-1.6, 0, -max(0.0, end1.z - 0.15)))
    elif end1.z < 2.2:
        toe_end = end1 + Vector((-3.2, 0, -max(0.05, end1.z - 0.1)))
    else:
        toe_end = end1 + Vector((-2.2, 0, -2.2))
    beam("RAMP_b", end1, toe_end, 6.4, 0.3, P['plate'], 0.05)
    for s in (-1, 1):
        beam(f"RAMP_rail{s}", top + Vector((0, s * 3.1, 0.3)), end1 + Vector((0, s * 3.1, 0.3)), 0.12, 0.25, P['orange'], 0.02)

def body_static(P):
    """build the body once (for animation); returns (objs, base matrices at landed height without kneel)."""
    objs = body(P)
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    for o in objs:   # bake the bay booleans (and bevels) so moving the ship doesn't re-cut every frame
        if o.type == 'MESH' and any(m.type == 'BOOLEAN' for m in o.modifiers):
            me = bpy.data.meshes.new_from_object(o.evaluated_get(dg))
            o.modifiers.clear(); old = o.data; o.data = me
    keep = []
    for o in objs:
        if o.name.endswith("_cut"): bpy.data.objects.remove(o, do_unlink=True)
        else: keep.append(o)
    bpy.context.view_layer.update()
    return keep, [o.matrix_world.copy() for o in keep]

def pose_dynamic(P, objs, base, pose=0.0, z0=0.0, comp=0.0, ramp_pose=None, kneel=0.0):
    """re-place a static body and rebuild only the moving parts (doors, legs, ramp)."""
    M = kneel_matrix(kneel) if kneel > 0 else Matrix.Identity(4)
    T = Matrix.Translation((0, 0, LIFT + z0))
    for o, b in zip(objs, base):
        if o.parent is None: o.matrix_world = M @ T @ b
    Mk = M if kneel > 0 else None
    door_open = min(1.0, max(0.0, (1 - pose) / 0.18))
    bay_doors(P, door_open, LIFT + z0, Mk)
    legs(P, min(1.0, pose / 0.82), z0, comp, Mk)
    ramp(P, pose if ramp_pose is None else ramp_pose, z0, Mk)

def build(pose=0.0, z0=0.0, comp=0.0, ramp_pose=None, kneel=0.0):
    P = palette()
    objs = body(P)
    lift_all(objs, LIFT + z0)
    M = kneel_matrix(kneel) if kneel > 0 else None
    if M is not None:
        bpy.context.view_layer.update()
        for o in objs:
            if o.parent is None: o.matrix_world = M @ o.matrix_world
    # gear: pose 1 = stowed, doors shut. Doors open over the first 18 %, then the legs move.
    door_open = min(1.0, max(0.0, (1 - pose) / 0.18))
    bay_doors(P, door_open, LIFT + z0, M)
    legs(P, min(1.0, pose / 0.82), z0, comp, M)
    ramp(P, pose if ramp_pose is None else ramp_pose, z0, M)
    labels = [
        ("cockpit", "Flight deck: flush window band at eye height + overhead hatch window", (26.0, 0, 7.0 + LIFT)),
        ("airlock", "Lift from the ground to the roof airlock", (16.5, 0, 8.0 + LIFT)),
        ("collar", "Docking collar on the airlock housing", (16.5, 0, 11.6 + LIFT)),
        ("fpod", "Front engine pods on shoulder arms; front legs fold into their bellies", (9.0, -10.5, 7.8 + LIFT)),
        ("rpod", "Rear engine pods on short pylons, canted fins; rear legs fold into their bellies", (-21.0, -11.5, 9.6 + LIFT)),
        ("bays", "Side bays off the galley (lockable doors)", (-6, -8.6, 7.6 + LIFT)),
        ("fuel", "Fuel + quantum drive blisters", (-11.6, -8.8, 3.6 + LIFT)),
        ("spine", "Olive armour spine on the flat roof", (-2, 0, 10.3 + LIFT)),
        ("ramp", "Two-part rear ramp 6.4 m wide", (-28.5, 0, 2.2)),
    ]
    decks = [("main deck", 2.4 + LIFT, -23.4, 20.4), ("upper deck", 5.4 + LIFT, -12.0, 27.5)]
    return labels, decks
