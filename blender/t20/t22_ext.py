# Brask Heavy Works T-20 "Bunkhouse": exterior (hand-designed hull, maker cues, two liveries).
# Coordinates: x forward (nose +x), y left (+y = far side from the landing camera), z up, metres. Ground z = 0.
# Camera side = -y (crew door, big galley window, side cargo door + ramp).
import bpy, bmesh, math
from mathutils import Vector, Matrix

# ROUND 3: hull traced from the approved turnaround at its drawn size (human = scale, 40 px/m), x 1.053 -> 15.0 m.
# nose tip x = +7.5, stern x = -7.5 ("xr" in comments = metres from the nose tip).
FLOOR = 1.45                     # deck top
LIN = 1.5                        # kit lining face half-width at the floor (2 cross cells of 1.5 m)
CEIL = FLOOR + 2.4
CUT = FLOOR + 0.95               # knee cut for the cutaway
SY = 2.16                        # flat side half width (outer skin) between the nose taper and the stern taper
def FRX(k): return 5.5 - 1.5 * k    # frame line k (FR0 = cockpit rear bulkhead, xr 2.0)

# openings on the camera (-y) side
CREW = (4.35, 5.35, 1.47, 3.67)           # x0, x1, z0, z1  (1.0 x 2.2 m), right behind the canopy like the sheet
WIN = (1.25, 3.75, 2.35, 3.45)            # big galley window (kit H_bigwindow), sheet xr 4.0-6.1
CARGO = (-5.75, -2.35, 1.45, 3.70)        # 2.7 x 2.3 m side cargo door, sheet xr 9.2-12.2
POD = dict(x=-2.2, y=4.8, z=5.25, r=0.98)   # engine pod centre (mirrored in y), sheet xr 9.7
MAIN_GEAR_X = -0.75

LIVERIES = {
    'factory': dict(main='#d9d5ca', low='#4d5154', band='#d9d5ca', stripe='#4d5154', belly='#3f4245',
                    spine='#6d7350', strap='#5e6367', cowl='#d6d4cd', wear=0.55, name=None),
    'longroad': dict(main='#7ea79e', low='#6c8a85', band='#e2dbc5', stripe='#8b3a21', belly='#40464a',
                     spine='#6a7050', strap='#566064', cowl='#cfccc2', wear=1.0, name='Long Road'),
}

XM = {}
def emat(name, hexcol, rough=0.6, metal=0.0, alpha=1.0, emit=None, estr=0.0):
    key = name
    if key in XM: return XM[key]
    h = hexcol.lstrip('#'); c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    c = [((x + .055) / 1.055) ** 2.4 if x > .04045 else x / 12.92 for x in c]
    m = bpy.data.materials.new(name); m.use_nodes = True
    p = m.node_tree.nodes.get("Principled BSDF")
    p.inputs["Base Color"].default_value = (*c, 1); p.inputs["Roughness"].default_value = rough
    p.inputs["Metallic"].default_value = metal
    if alpha < 1: p.inputs["Alpha"].default_value = alpha
    if emit:
        h = emit.lstrip('#'); e = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
        p.inputs["Emission Color"].default_value = (*e, 1); p.inputs["Emission Strength"].default_value = estr
    m.diffuse_color = (*c, 1)
    XM[key] = m; return m

def mats(liv):
    L = LIVERIES[liv]
    return dict(
        main=emat('ext_main', L['main'], .55), low=emat('ext_low', L['low'], .6), band=emat('ext_band', L['band'], .55),
        stripe=emat('ext_stripe', L['stripe'], .55), belly=emat('ext_belly', L['belly'], .65), spine=emat('ext_spine', L['spine'], .6),
        strap=emat('ext_strap', L['strap'], .5, .3), cowl=emat('ext_cowl', L['cowl'], .5),
        frame=emat('x_frame', '#3c4043', .5, .3), dark=emat('x_dark', '#26282a', .6, .2), steel=emat('x_steel', '#8f9496', .4, .7),
        noz=emat('x_noz', '#3a3633', .45, .6), nozin=emat('nozin', '#1d1b1a', .5, .3),
        orange=emat('x_orange', '#b8582a', .5), glass=emat('xglass', '#40565e', .08, 0, .45), wglass=emat('xglass_warm', '#6a5a44', .1, 0, .55, '#ffb15e', 1.0),
        lamp=emat('x_lamp', '#ffd9a0', .4, 0, 1, '#ffd9a0', 6.0), tread=emat('x_tread', '#55595b', .7, .3),
        stencil=emat('x_stencil', '#2a2b2c', .7), cream=emat('x_cream', '#e8e0c8', .6), rust=emat('x_rust', '#7b3a1e', .8),
        canvas=emat('x_canvas', '#6b6544', .85), crate=emat('x_crate', '#6f6a4c', .7), redc=emat('x_redc', '#9a3324', .6),
        hand_r=emat('x_hand_r', '#b8402e', .7), hand_y=emat('x_hand_y', '#d6a531', .7), hand_b=emat('x_hand_b', '#3f6fa8', .7),
        hand_g=emat('x_hand_g', '#5d9a64', .7))

# ------------------------------------------------------------------ helpers
def mk(name, bm, mat=None, coll=None, smooth=False, bevel=0.0):
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new(name, me)
    (coll or bpy.context.scene.collection).objects.link(o)
    if mat is not None: me.materials.append(mat)
    for f in me.polygons: f.use_smooth = smooth
    if bevel > 0:
        b = o.modifiers.new("bev", 'BEVEL'); b.width = bevel; b.segments = 1; b.limit_method = 'ANGLE'; b.angle_limit = math.radians(30)
    o['ext'] = 1
    return o

def bx(name, c, s, mat, bevel=0.02, rot=None):
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts: v.co = Vector((v.co.x * s[0], v.co.y * s[1], v.co.z * s[2]))
    o = mk(name, bm, mat, bevel=bevel); o.location = c
    if rot: o.rotation_euler = rot
    return o

def prism_x(name, pts_yz, x0, x1, mat, bevel=0.02):
    """extrude a (y, z) outline along x from x0 to x1."""
    bm = bmesh.new()
    a = [bm.verts.new((x0, y, z)) for y, z in pts_yz]; b = [bm.verts.new((x1, y, z)) for y, z in pts_yz]
    n = len(pts_yz)
    bm.faces.new(a[::-1]); bm.faces.new(b)
    for i in range(n):
        j = (i + 1) % n; bm.faces.new((a[i], a[j], b[j], b[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return mk(name, bm, mat, bevel=bevel)

def prism_y(name, pts_xz, y0, y1, mat, bevel=0.02):
    bm = bmesh.new()
    a = [bm.verts.new((x, y0, z)) for x, z in pts_xz]; b = [bm.verts.new((x, y1, z)) for x, z in pts_xz]
    n = len(pts_xz); bm.faces.new(a[::-1]); bm.faces.new(b)
    for i in range(n):
        j = (i + 1) % n; bm.faces.new((a[i], a[j], b[j], b[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return mk(name, bm, mat, bevel=bevel)

def chamf(w, h, c, cx=0.0, cz=0.0):
    x0, x1, z0, z1 = cx - w / 2, cx + w / 2, cz - h / 2, cz + h / 2
    return [(x0 + c, z0), (x1 - c, z0), (x1, z0 + c), (x1, z1 - c), (x1 - c, z1), (x0 + c, z1), (x0, z1 - c), (x0, z0 + c)]

def rrect(w, h, r, cx=0.0, cz=0.0, n=5):
    pts = []
    for (sx, sz, a0) in ((1, -1, -90), (1, 1, 0), (-1, 1, 90), (-1, -1, 180)):
        ccx, ccz = cx + sx * (w / 2 - r), cz + sz * (h / 2 - r)
        for i in range(n + 1):
            a = math.radians(a0 + 90 * i / n); pts.append((ccx + r * math.cos(a), ccz + r * math.sin(a)))
    return pts

def tube(name, pts, r, mat, res=6):
    cu = bpy.data.curves.new(name, 'CURVE'); cu.dimensions = '3D'; cu.bevel_depth = r; cu.bevel_resolution = 1
    sp = cu.splines.new('POLY'); sp.points.add(len(pts) - 1)
    for i, p in enumerate(pts): sp.points[i].co = (*p, 1)
    o = bpy.data.objects.new(name, cu); bpy.context.scene.collection.objects.link(o)
    cu.materials.append(mat); o['ext'] = 1; return o

def beam(name, p1, p2, w, h, mat, bevel=0.02):
    a, b = Vector(p1), Vector(p2); d = b - a
    o = bx(name, (a + b) / 2, (w, h, d.length), mat, bevel)
    o.rotation_mode = 'QUATERNION'; o.rotation_quaternion = d.to_track_quat('Z', 'Y'); return o

def cyl_x(name, c, r, L, mat, n=24, smooth=True, r2=None):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=n, radius1=r, radius2=r if r2 is None else r2, depth=L)
    bmesh.ops.rotate(bm, verts=bm.verts, cent=(0, 0, 0), matrix=Matrix.Rotation(math.radians(90), 3, 'Y'))
    o = mk(name, bm, mat, smooth=smooth); o.location = c; return o

def cyl_y(name, c, r, L, mat, n=24, smooth=True):
    bm = bmesh.new(); bmesh.ops.create_cone(bm, cap_ends=True, segments=n, radius1=r, radius2=r, depth=L)
    bmesh.ops.rotate(bm, verts=bm.verts, cent=(0, 0, 0), matrix=Matrix.Rotation(math.radians(90), 3, 'X'))
    o = mk(name, bm, mat, smooth=smooth); o.location = c; return o

def text(name, body, loc, size, mat, rot=(math.radians(90), 0, 0), align='CENTER', coll=None, shear=0.0, ext=0.003):
    cu = bpy.data.curves.new(name, 'FONT'); cu.body = body; cu.size = size; cu.align_x = align; cu.align_y = 'CENTER'
    cu.extrude = ext; cu.shear = shear
    o = bpy.data.objects.new(name, cu); (coll or bpy.context.scene.collection).objects.link(o)
    o.location = loc; o.rotation_euler = rot; cu.materials.append(mat); o['ext'] = 1; o['decal'] = 1
    return o

# ------------------------------------------------------------------ hull
# station: x, zb (belly), hwb (belly half width), zl (lower chamfer top), hw (side half width), zu (upper chamfer start),
#          zt (roof), hwt (roof half width)
FULL = (0.93, 1.30, 1.90, 2.16, 3.75, 4.74, 1.24)
STATIONS = [(-7.50, 1.65, 1.00, 2.15, 2.05, 3.60, 4.30, 1.15),      # stern face: big octagon (sheet rear view)
            (-6.70, 1.20, 1.15, 1.88, 2.12, 3.72, 4.55, 1.20),      # belly sweeps up behind the hold, roof chamfers down
            (-5.90,) + FULL, (-5.00,) + FULL, (5.20,) + FULL,
            (5.90, 1.05, 1.15, 1.85, 1.85, 3.72, 4.62, 1.12),       # nose taper (plan + profile)
            (6.75, 1.50, 0.95, 1.92, 1.45, 3.58, 4.30, 0.95),       # raked windscreen: z 3.6 at the tip -> roof (sheet side view)
            (7.15, 1.75, 0.85, 2.00, 1.25, 3.42, 3.95, 0.84),
            (7.50, 2.00, 0.75, 2.20, 1.05, 3.25, 3.60, 0.74)]       # nose face
ROWS = [2.3, 2.37, 2.75, 3.1]

def _qb(p0, c, p1, t):
    return ((1 - t) ** 2 * p0[0] + 2 * (1 - t) * t * c[0] + t * t * p1[0], (1 - t) ** 2 * p0[1] + 2 * (1 - t) * t * c[1] + t * t * p1[1])

CROWN = 0.07     # roof crown (round 2: "a bit more of a curve")
def sec(st):
    x, zb, hwb, zl, hw, zu, zt, hwt = st
    rz = []
    for i, r in enumerate(ROWS):
        lo = zl + 0.02 * (i + 1); hi = zu - 0.02 * (len(ROWS) - i); rz.append(min(max(r, lo), hi))
    # rounded shoulders: the 45 deg chamfers become soft arcs (control point at the box corner, pulled in 35 %)
    cu = (hw - 0.35 * (hw - hwt), zt - 0.35 * (zt - zu)); cl = (hw - 0.35 * (hw - hwb), zb + 0.35 * (zl - zb))
    low = [_qb((hwb, zb), cl, (hw, zl), t) for t in (1 / 3, 2 / 3)]
    up = [_qb((hw, zu), cu, (hwt, zt), t) for t in (0.25, 0.5, 0.75)]
    roof = [(hwt * 0.5, zt + CROWN * 0.75)]
    # round 3: flat 45 deg folded plates exactly like the sheet (no rounding, flat roof)
    right = [(hwb, zb), (hw, zl)] + [(hw, z) for z in rz] + [(hw, zu), (hwt, zt)]
    mid = []
    left = [(-y, z) for y, z in reversed(right)]
    return x, right + mid + left

def hw_at(z, st=None):
    """outer half width of the full section at height z."""
    _, zb, hwb, zl, hw, zu, zt, hwt = st or ((0,) + FULL)
    if z <= zb: return hwb
    if z < zl: return hwb + (hw - hwb) * (z - zb) / (zl - zb)
    if z <= zu: return hw
    if z < zt: return hw + (hwt - hw) * (z - zu) / (zt - zu)
    return hwt

def hull(P, liv):
    bm = bmesh.new(); rings = []
    for st in STATIONS:
        x, pts = sec(st); rings.append([bm.verts.new((x, y, z)) for y, z in pts])
    n = len(rings[0])
    for a, b in zip(rings, rings[1:]):
        for i in range(n):
            j = (i + 1) % n; bm.faces.new((a[i], a[j], b[j], b[i]))
    bm.faces.new(rings[0][::-1])
    # nose cap: small inset so the nose plate reads as a separate panel
    last = rings[-1]; cz = 2.85
    inner = [bm.verts.new((7.53, v.co.y * 0.8, cz + (v.co.z - cz) * 0.8)) for v in last]
    for i in range(n):
        j = (i + 1) % n; bm.faces.new((last[i], last[j], inner[j], inner[i]))
    bm.faces.new(inner)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    MAT = [P['main'], P['low'], P['band'], P['stripe'], P['belly'], P['glass'], P['frame']]
    idx = {id(m): i for i, m in enumerate(MAT)}
    glass = []
    for f in bm.faces:
        c = f.calc_center_median(); nz = f.normal.z
        if c.x > 5.45 and c.z > 3.3 and abs(f.normal.y) < 0.85 and not (c.x > 7.49 and abs(f.normal.x) > 0.9): k = 5; glass.append(f)   # framed canopy
        elif nz < -0.3: k = 4
        elif c.z < 2.3: k = 1
        elif c.z < 2.37: k = 3
        elif c.z < 2.75 and abs(f.normal.z) < 0.3: k = 2
        else: k = 0
        if f.normal.x > 0.95 and c.x > 7.45: k = 4 if c.z < 2.5 else 0
        f.material_index = k
    r = bmesh.ops.inset_individual(bm, faces=glass, thickness=0.11, depth=-0.02)
    for f in r['faces']: f.material_index = 0          # white painted canopy frames (sheet)
    o = mk('HULL', bm)
    for m in MAT: o.data.materials.append(m)
    s = o.modifiers.new('shell', 'SOLIDIFY'); s.thickness = 0.1; s.offset = -1; s.use_even_offset = True
    return o


# ------------------------------------------------------------------ bubble canopy (round 2: single seat, like the concept)
# sections: x, w (side half width), zs (top of the upright side), zt (crown), wt (crown half width)
CANOPY = [(6.05, 1.40, 3.95, 4.70, 0.80), (6.60, 1.48, 3.70, 4.58, 0.88), (7.40, 1.48, 3.48, 4.40, 0.88),
          (8.30, 1.38, 3.22, 4.06, 0.78), (9.00, 1.15, 3.00, 3.62, 0.60), (9.55, 0.85, 2.80, 3.10, 0.40)]
def canopy_sec(w, zs, zt, wt, z0, d=0.0):
    w, zs, zt, wt = w - d, zs - d, zt - d, max(wt - d, 0.1)
    c = (w - 0.3 * (w - wt), zt - 0.3 * (zt - zs))
    right = [(w, z0), (w, zs), _qb((w, zs), c, (wt, zt), 0.5), (wt, zt), (wt * 0.4, zt + 0.03)]
    return right + [(-y, z) for y, z in reversed(right)]

def _loft(name, secs, mat=None):
    bm = bmesh.new(); rings = [[bm.verts.new((x, y, z)) for y, z in pts] for x, pts in secs]
    n = len(rings[0])
    for a, b in zip(rings, rings[1:]):
        for i in range(n):
            j = (i + 1) % n; bm.faces.new((a[i], a[j], b[j], b[i]))
    bm.faces.new(rings[0][::-1]); bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm

def canopy(P):
    bm = _loft('canopy', [(x, canopy_sec(w, zs, zt, wt, 2.45)) for x, w, zs, zt, wt in CANOPY])
    glass = []
    for f in bm.faces:
        c = f.calc_center_median()
        if c.x < 6.55 and f.normal.z > 0.3: f.material_index = 2          # hood plate over the rear of the bubble
        elif f.normal.z < -0.5 or c.z < 2.7: f.material_index = 1         # base (inside the hull)
        else: f.material_index = 0; glass.append(f)
    r = bmesh.ops.inset_individual(bm, faces=glass, thickness=0.06, depth=-0.012)
    for f in r['faces']: f.material_index = 1
    o = mk('canopy', bm)
    for mm in (P['glass'], P['frame'], P['main']): o.data.materials.append(mm)
    o['canopy'] = 1
    out = [o]
    # bare frame hoops over the bubble at each section (the maker leaves frames bare)
    for o2 in out[1:]: o2['canopy'] = 1
    return out

def canopy_cutter():
    bm = _loft('cut_canopy', [(x, canopy_sec(w, zs, zt, wt, 1.95, 0.07)) for x, w, zs, zt, wt in CANOPY[1:]] )
    c = mk('cut_canopy', bm); c.hide_render = True; c.hide_viewport = True; c['cutter'] = 1
    return c

def cutters():
    """opening cutters on the camera side (applied to the hull shell + adapter ribs)."""
    cs = []
    x0, x1, z0, z1 = CREW; cs.append(prism_y('cut_crew', chamf(x1 - x0, z1 - z0, 0.12, (x0 + x1) / 2, (z0 + z1) / 2), -2.61, -1.56, None, 0))
    x0, x1, z0, z1 = WIN; cs.append(prism_y('cut_win', rrect(x1 - x0, z1 - z0, 0.22, (x0 + x1) / 2, (z0 + z1) / 2), -2.61, -1.56, None, 0))
    x0, x1, z0, z1 = CARGO; cs.append(prism_y('cut_cargo', chamf(x1 - x0, z1 - z0, 0.15, (x0 + x1) / 2, (z0 + z1) / 2 + 0.0), -2.61, -1.56, None, 0))
    for c in cs: c.hide_render = True; c.hide_viewport = True; c['cutter'] = 1
    return cs

def bool_cut(o, cs):
    for c in cs:
        b = o.modifiers.new('cut_' + c.name, 'BOOLEAN'); b.object = c; b.operation = 'DIFFERENCE'; b.solver = 'EXACT'

def band_x(name, outer, inner, x0, x1, mat, bevel=0.01):
    """hollow band around the hull between two (y, z) loops of the same length."""
    bm = bmesh.new(); n = len(outer)
    oa = [bm.verts.new((x0, y, z)) for y, z in outer]; ob = [bm.verts.new((x1, y, z)) for y, z in outer]
    ia = [bm.verts.new((x0, y, z)) for y, z in inner]; ib = [bm.verts.new((x1, y, z)) for y, z in inner]
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((oa[i], oa[j], ob[j], ob[i])); bm.faces.new((ia[j], ia[i], ib[i], ib[j]))
        bm.faces.new((oa[j], oa[i], ia[i], ia[j])); bm.faces.new((ob[i], ob[j], ib[j], ib[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return mk(name, bm, mat, bevel=bevel)

def grow(pts, d):
    """offset a convex section outward by ~d (per-vertex along the average normal)."""
    n = len(pts); out = []
    cy, cz = 0.0, sum(z for _, z in pts) / n
    for i in range(n):
        p0, p1, p2 = Vector((0, *pts[i - 1])), Vector((0, *pts[i])), Vector((0, *pts[(i + 1) % n]))
        e1 = (p1 - p0); e2 = (p2 - p1)
        n1 = Vector((0, e1.z, -e1.y)).normalized() if e1.length > 1e-6 else Vector()
        n2 = Vector((0, e2.z, -e2.y)).normalized() if e2.length > 1e-6 else Vector()
        nn = (n1 + n2)
        if nn.length < 1e-6: nn = n1 or n2
        nn.normalize()
        if nn.dot(p1 - Vector((0, cy, cz))) < 0: nn = -nn
        out.append((p1.y + nn.y * d, p1.z + nn.z * d))
    return out

def straps(P):
    """bare frame straps around the hull (the maker leaves frames bare) at chosen frame lines."""
    out = []
    for x in (5.5, 4.0, 1.0, -0.5, -2.0):
        _, pts = sec((x,) + FULL)
        w = 0.2 if x not in (-2.0, -5.0) else 0.14
        o = band_x('strap', grow(pts, 0.035), grow(pts, -0.02), x - w / 2, x + w / 2, P['strap'], 0.01); out.append(o)
    return out

def spine(P):
    """olive spine along the roof + the saddle that carries the winglets."""
    out = []
    pts = [(-0.74, 4.76), (0.74, 4.76), (0.62, 5.06), (-0.62, 5.06)]
    out.append(prism_x('spine', pts, -0.3, 5.25, P['spine'], 0.03))
    out.append(prism_y('spine_nose', [(5.25, 4.76), (5.55, 4.76), (5.25, 5.06)], -0.62, 0.62, P['spine'], 0.0))
    sad = [(-2.25, 4.25), (2.25, 4.25), (2.25, 4.85), (1.65, 5.15), (-1.65, 5.15), (-2.25, 4.85)]
    s = prism_x('saddle', sad, -3.5, 0.3, P['spine'], 0.03); out.append(s)
    out.append(prism_y('saddle_f', [(0.3, 4.72), (0.72, 4.72), (0.3, 5.15)], -1.65, 1.65, P['spine'], 0.0))
    out.append(prism_y('saddle_r', [(-3.5, 4.72), (-3.92, 4.72), (-3.5, 5.15)], -1.65, 1.65, P['spine'], 0.0))
    out.append(cyl_y('hatch_ring', (-1.5, 0, 5.18), 0.42, 0.08, P['strap'], 24, False)); out[-1].rotation_euler = (math.radians(90), 0, 0)
    out.append(cyl_y('hatch_lid', (-1.5, 0, 5.23), 0.34, 0.06, P['spine'], 24, False)); out[-1].rotation_euler = (math.radians(90), 0, 0)
    for i in range(6): out.append(bx('grille', (-2.45 - i * 0.18, 0, 5.17), (0.08, 1.3, 0.04), P['dark'], 0.0))
    for yy in (-0.5, 0.5): out.append(bx('roofhatch', (-4.7, yy, 4.81), (0.75, 0.7, 0.05), P['strap'], 0.01))
    return out

def winglets_and_pods(P, tilt=0.0):
    """swept winglets carrying round engine pods; tilt 0 = nozzle aft (flight / parked), 1 = nozzle down (hover)."""
    out = []; px, py, pz, pr = POD['x'], POD['y'], POD['z'], POD['r']
    for sg in (1, -1):
        # winglet: root on the saddle side, swept back, slight dihedral; flattened hexagon section
        root = [(px + 2.5, 1.95, 4.45), (px - 1.3, 1.95, 4.45)]; tip = [(px + 0.85, py - 1.05, pz), (px - 0.85, py - 1.05, pz)]
        th_r, th_t = 0.30, 0.22
        bm = bmesh.new(); vs = []
        for (xa, ya, za), (xb, yb, zb_) in ((root[0], tip[0]), (root[1], tip[1])):
            pass
        def sect(lead, trail, th):
            (x0, y, z), (x1, _, _) = lead, trail; c = (x1 - x0)
            return [(x0, y, z), (x0 + c * 0.18, y, z + th), (x1 - c * 0.12, y, z + th * 0.8), (x1, y, z),
                    (x1 - c * 0.12, y, z - th * 0.8), (x0 + c * 0.18, y, z - th)]
        A = [bm.verts.new((x, y * sg, z)) for x, y, z in sect(root[0], root[1], th_r)]
        B = [bm.verts.new((x, y * sg, z)) for x, y, z in sect(tip[0], tip[1], th_t)]
        for i in range(6):
            j = (i + 1) % 6; bm.faces.new((A[i], A[j], B[j], B[i]))
        bm.faces.new(A[::-1]); bm.faces.new(B)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        w = mk('wing', bm, None, bevel=0.02)
        w.data.materials.append(P['main']); w.data.materials.append(P['spine'])
        for f in w.data.polygons: f.material_index = 1 if f.normal.z > 0.5 else 0
        out.append(w)
        # pivot housing at the tip (the pod turns about it)
        out.append(cyl_y('pivot', (px, sg * (py - 1.02), pz), 0.42, 0.42, P['strap'], 20))
        out.append(cyl_y('pivotcap', (px, sg * (py - 0.86), pz), 0.3, 0.1, P['steel'], 20))
        # pod (built about its own centre, then turned)
        pod = []
        prof = [(1.98, 0.78), (2.04, 0.88), (1.92, 0.96), (1.4, pr), (-1.1, pr), (-1.35, 0.93)]
        bm = bmesh.new(); N = 28; rings = []
        for x, r in prof:
            rings.append([bm.verts.new((x, r * math.cos(2 * math.pi * i / N), r * math.sin(2 * math.pi * i / N))) for i in range(N)])
        for a, b in zip(rings, rings[1:]):
            for i in range(N):
                j = (i + 1) % N; bm.faces.new((a[i], a[j], b[j], b[i]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        pod.append(mk('cowl', bm, P['cowl'], smooth=True))
        # cowl bands + access panel seams
        for xb, w_ in ((0.85, 0.16), (-0.45, 0.12)):
            pod.append(cyl_x('band', (xb, 0, 0), pr + 0.025, w_, P['strap'], 28))
        # intake: dark fan face + spinner
        pod.append(cyl_x('fan', (1.82, 0, 0), 0.8, 0.06, P['dark'], 28))
        for i in range(10):
            a = 2 * math.pi * i / 10
            b = bx('blade', (1.86, 0.42 * math.cos(a), 0.42 * math.sin(a)), (0.03, 0.12, 0.62), P['steel'], 0.0)
            b.rotation_euler = (a + math.pi / 2 + 0.4, 0, 0); pod.append(b)
        pod.append(cyl_x('spinner', (1.92, 0, 0), 0.2, 0.22, P['steel'], 20, True, 0.06))
        # nozzle: tapered dark petals + inner cone
        bm = bmesh.new(); rings = []
        for x, r in ((-1.3, 0.9), (-1.8, 0.82), (-2.15, 0.72)):
            rings.append([bm.verts.new((x, r * math.cos(2 * math.pi * i / 16), r * math.sin(2 * math.pi * i / 16))) for i in range(16)])
        for a, b in zip(rings, rings[1:]):
            for i in range(16):
                j = (i + 1) % 16; bm.faces.new((a[i], a[j], b[j], b[i]))
        pod.append(mk('nozzle', bm, P['noz'], smooth=False))
        pod.append(cyl_x('nozin', (-1.95, 0, 0), 0.62, 0.3, P['nozin'], 16))
        pod.append(cyl_x('nozcone', (-2.05, 0, 0), 0.28, 0.5, P['dark'], 16, True, 0.08))
        # mount yoke towards the pivot
        pod.append(bx('yoke', (0.1, -sg * (pr - 0.05), 0), (1.0, 0.25, 0.5), P['strap'], 0.04))
        pod.append(bx('stripe', (1.0, 0, pr + 0.01), (0.5, 0.18, 0.02), P['orange'], 0.0))
        M4 = Matrix.Translation((px, sg * py, pz)) @ Matrix.Rotation(math.radians(-90 * tilt), 4, 'Y')
        for o in pod:
            o.matrix_basis = M4 @ o.matrix_basis; o['pod'] = 1
        out += pod
    return out

def gear(P, deployed=1.0):
    """side-out main gear from hull-side sponsons + a nose leg. deployed 1 = legs out, 0 = tucked (bay doors shut)."""
    out = []
    for sg in (1, -1):
        # sponson fairing on the lower hull side, just ahead of the cargo door
        sp = [(-3.95 + 0.0, 1.0), (-1.65, 1.0)]
        prof = [(sg * 1.3, 0.92), (sg * 2.35, 1.05), (sg * 2.45, 1.4), (sg * 2.45, 1.7), (sg * 2.2, 1.9), (sg * 1.95, 1.9), (sg * 1.5, 1.4)]
        f = prism_x('sponson', prof, MAIN_GEAR_X - 1.35, MAIN_GEAR_X + 1.35, P['low'], 0.04); out.append(f)
        out.append(prism_y('spon_f', [(MAIN_GEAR_X + 1.35, 1.0), (MAIN_GEAR_X + 1.7, 1.45), (MAIN_GEAR_X + 1.35, 1.9)], sg * 2.1, sg * 2.45, P['low'], 0.0))
        if deployed > 0.5:
            hip = Vector((MAIN_GEAR_X, sg * 2.15, 1.15)); knee = Vector((MAIN_GEAR_X, sg * 3.0, 0.72)); foot = Vector((MAIN_GEAR_X, sg * 3.3, 0.28))
            out.append(beam('thigh', hip, knee, 0.34, 0.28, P['steel'], 0.03))
            out.append(beam('shin', knee, foot, 0.26, 0.22, P['steel'], 0.03))
            out.append(beam('piston', (MAIN_GEAR_X + 0.32, sg * 2.4, 1.75), (MAIN_GEAR_X + 0.32, sg * 2.9, 0.85), 0.11, 0.11, P['steel'], 0.01))
            out.append(beam('piston2', (MAIN_GEAR_X - 0.32, sg * 2.4, 1.75), (MAIN_GEAR_X - 0.32, sg * 2.9, 0.85), 0.11, 0.11, P['steel'], 0.01))
            out.append(cyl_x('kneej', tuple(knee), 0.2, 0.42, P['strap'], 16))
            out.append(cyl_x('hipj', tuple(hip), 0.22, 0.5, P['strap'], 16))
            # ski pad (the sheet's skid feet)
            pad = [(-1.05, 0.0), (0.9, 0.0), (1.1, 0.12), (0.95, 0.2), (-0.95, 0.2), (-1.2, 0.1)]
            out.append(prism_y('pad', [(MAIN_GEAR_X + a, b) for a, b in pad], sg * 3.0, sg * 3.6, P['dark'], 0.02))
            out.append(bx('ankle', (MAIN_GEAR_X, sg * 3.3, 0.3), (0.42, 0.32, 0.22), P['strap'], 0.03))
            # bay doors swung down, hinged at the sponson outer edge
            d = bx('baydoor', (MAIN_GEAR_X, sg * 2.6, 0.82), (1.9, 0.06, 0.6), P['low'], 0.01); d.rotation_euler = (math.radians(-12 * sg), 0, 0)
            out.append(d)
        else:
            out.append(bx('baydoor', (MAIN_GEAR_X, sg * 1.9, 1.0), (2.2, 1.1, 0.04), P['low'], 0.01))
    # nose leg (centre) under the cockpit, sheet xr 1.05
    if deployed > 0.5:
        NX = 6.45
        out.append(beam('noseleg', (NX, 0, 1.4), (NX, 0, 0.3), 0.3, 0.3, P['steel'], 0.03))
        out.append(beam('nosepist', (NX - 0.35, 0, 1.3), (NX - 0.05, 0, 0.55), 0.1, 0.1, P['steel'], 0.01))
        out.append(cyl_x('nosej', (NX, 0, 0.7), 0.17, 0.36, P['strap'], 16))
        pad = [(-0.75, 0.0), (0.75, 0.0), (0.9, 0.12), (0.75, 0.2), (-0.75, 0.2), (-0.9, 0.1)]
        out.append(prism_y('npad', [(NX + a, b) for a, b in pad], -0.45, 0.45, P['dark'], 0.02))
        for sg in (1, -1):
            d = bx('nosedoor', (NX, sg * 0.5, 1.08), (1.3, 0.05, 0.45), P['belly'], 0.01); d.rotation_euler = (math.radians(14 * sg), 0, 0); out.append(d)
    return out

def crew_door(P, ladder=True):
    out = []; x0, x1, z0, z1 = CREW; xc = (x0 + x1) / 2; y = -2.160
    fr = prism_y('door_frame', chamf(x1 - x0 + 0.24, z1 - z0 + 0.2, 0.18, xc, (z0 + z1) / 2), y - 0.05, y + 0.12, P['strap'], 0.02)
    hole = prism_y('dcut', chamf(x1 - x0, z1 - z0, 0.12, xc, (z0 + z1) / 2), y - 0.3, y + 0.4, None, 0); hole.hide_render = True; hole.hide_viewport = True
    bool_cut(fr, [hole]); out.append(fr)
    leaf = prism_y('door_leaf', chamf(x1 - x0 - 0.02, z1 - z0 - 0.02, 0.11, xc, (z0 + z1) / 2), y + 0.0, y + 0.08, P['main'], 0.01)
    out.append(leaf)
    out.append(prism_y('door_win', rrect(0.36, 0.3, 0.06, xc, 3.2), y - 0.012, y + 0.01, P['wglass'], 0.0))
    out.append(prism_y('door_winr', rrect(0.44, 0.38, 0.08, xc, 3.2), y - 0.006, y + 0.03, P['strap'], 0.0))
    out.append(bx('door_handle', (xc + 0.32, y - 0.03, 2.5), (0.04, 0.06, 0.26), P['orange'], 0.01))
    for xx in (x0 - 0.28, x1 + 0.28):      # grab bars (made for hands)
        out.append(tube('grab', [(xx, y - 0.02, 2.1), (xx, y - 0.12, 2.17), (xx, y - 0.12, 3.0), (xx, y - 0.02, 3.07)], 0.025, P['orange']))
    out.append(bx('door_lamp', (xc, y - 0.04, z1 + 0.22), (0.3, 0.06, 0.07), P['lamp'], 0.01))
    if ladder:                               # fold-down ladder from the sill to the ground
        top = Vector((0, -2.190, 1.43)); bot = Vector((0, -2.530, 0.02))
        for xx in (xc - 0.25, xc + 0.25):
            out.append(beam('lrail', (xx, top.y, top.z), (xx, bot.y, bot.z), 0.05, 0.05, P['steel'], 0.005))
        for i in range(1, 5):
            t = i / 5; p = top.lerp(bot, t)
            out.append(bx('rung', (xc, p.y, p.z), (0.5, 0.05, 0.035), P['steel'], 0.005))
    return out

def big_window_outside(P):
    """maker signature: big rounded window into the galley, bolted steel surround, warm glow inside."""
    out = []; x0, x1, z0, z1 = WIN; xc, zc = (x0 + x1) / 2, (z0 + z1) / 2
    sur = prism_y('win_surround', rrect(x1 - x0 + 0.3, z1 - z0 + 0.3, 0.32, xc, zc), -2.240, -2.010, P['strap'], 0.015)
    hole = prism_y('wcut', rrect(x1 - x0, z1 - z0, 0.22, xc, zc), -2.610, -1.510, None, 0); hole.hide_render = True; hole.hide_viewport = True
    bool_cut(sur, [hole]); out.append(sur)
    out.append(prism_y('win_glass', rrect(x1 - x0 + 0.02, z1 - z0 + 0.02, 0.22, xc, zc), -2.150, -2.110, P['wglass'], 0.0))
    # reveal tunnel to the kit wall (adapter)
    rv = prism_y('win_reveal', rrect(x1 - x0 + 0.08, z1 - z0 + 0.08, 0.25, xc, zc), -2.110, -1.710, P['frame'], 0.0)
    h2 = prism_y('wcut2', rrect(x1 - x0, z1 - z0, 0.22, xc, zc), -2.610, -1.510, None, 0); h2.hide_render = True; h2.hide_viewport = True
    bool_cut(rv, [h2]); out.append(rv)
    # bolts on an even pitch around the surround
    pts = rrect(x1 - x0 + 0.17, z1 - z0 + 0.17, 0.26, xc, zc, 6); n = len(pts); acc = 0.0; last = pts[0]
    for i, p in enumerate(pts):
        d = math.dist(p, last); acc += d; last = p
        if acc >= 0.15 or i == 0:
            acc = 0.0; o = cyl_y('bolt', (p[0], -2.250, p[1]), 0.016, 0.02, P['steel'], 8, False); out.append(o)
    # little rain brow over the window
    out.append(bx('win_brow', (xc, -2.240, z1 + 0.22), (x1 - x0 + 0.1, 0.12, 0.05), P['strap'], 0.01))
    return out

def cargo_door(P, opened=1.0):
    """side cargo door: one leaf hinged at the sill that folds down into a ramp (+ toe plate when fully open)."""
    out = []; x0, x1, z0, z1 = CARGO; xc = (x0 + x1) / 2; W = x1 - x0
    hy = -2.080; hz = z0
    fr = prism_y('cargo_frame', chamf(W + 0.3, z1 - z0 + 0.18, 0.2, xc, (z0 + z1) / 2 + 0.05), -2.230, -1.990, P['strap'], 0.02)
    hole = prism_y('ccut', chamf(W, z1 - z0, 0.15, xc, (z0 + z1) / 2), -2.610, -1.510, None, 0); hole.hide_render = True; hole.hide_viewport = True
    bool_cut(fr, [hole]); out.append(fr)
    out.append(bx('sill', (xc, -1.710, hz - 0.03), (W, 0.8, 0.06), P['steel'], 0.01))
    L = z1 - z0 - 0.04; toe = 0.75
    ang_open = -math.degrees(math.asin(min(1.0, hz / (L + toe))))
    a = 90 + (ang_open - 90) * opened                 # leaf angle above horizontal (outward = -y)
    R = Matrix.Translation((0, hy, hz)) @ Matrix.Rotation(math.radians(90 - a), 4, 'X')
    # leaf modelled closed (standing up along +z from the hinge), then turned about the hinge line (x axis)
    leaf = []
    leaf.append(bx('leaf', (xc, -0.06, L / 2), (W - 0.04, 0.12, L), P['main'], 0.015))
    for xx in (x0 + 0.05, x1 - 0.05): leaf.append(bx('leaf_lip', (xx, 0.02, L / 2), (0.08, 0.16, L), P['strap'], 0.01))
    for i in range(4): leaf.append(bx('tread', (xc, 0.012, 0.3 + i * 0.5), (W - 0.3, 0.02, 0.36), P['tread'], 0.006))
    leaf.append(bx('leaf_rib', (xc, -0.13, L * 0.5), (0.12, 0.04, L - 0.2), P['strap'], 0.005))
    if opened > 0.98:
        leaf.append(bx('toe', (xc, -0.03, L + toe / 2 - 0.02), (W - 0.2, 0.06, toe), P['tread'], 0.01))
        leaf.append(bx('toe_edge', (xc, -0.03, L + toe - 0.04), (W - 0.2, 0.07, 0.08), P['orange'], 0.005))
    for o in leaf: o.matrix_basis = R @ o.matrix_basis; o['ramp'] = 1
    out += leaf
    if opened > 0.02:                                  # two struts from the frame head to 60 % down the leaf
        p_leaf = R @ Vector((0, 0.0, L * 0.62))
        for xx in (x0 + 0.12, x1 - 0.12):
            out.append(beam('strut', (xx, -2.130, z1 - 0.2), (xx, p_leaf.y, p_leaf.z), 0.07, 0.07, P['steel'], 0.005))
    return out

def side_hw(x):
    """flat-side half width of the hull at x (interpolated along the stations)."""
    st = STATIONS
    if x <= st[0][0]: return st[0][4]
    for a_, b_ in zip(st, st[1:]):
        if a_[0] <= x <= b_[0]:
            t = (x - a_[0]) / (b_[0] - a_[0]); return a_[4] + (b_[4] - a_[4]) * t
    return st[-1][4]

def details(P, liv):
    out = []; L = LIVERIES[liv]
    st = P['stencil']; y = -SY - 0.012
    for k, x in ((1, FRX(1) - 0.2), (3, FRX(3) + 0.2), (5, FRX(5) + 0.3)):
        out.append(text('fr', f'FR {k}', (x, y, 3.65), 0.13, st))
    out.append(text('cls', 'T-20', (6.05, -side_hw(6.05) - 0.012, 2.7), 0.16, st))
    out.append(text('maker', 'BRASK HEAVY WORKS', (-0.6, y, 3.62), 0.09, st))
    out.append(text('loc', 'M-07-P', (-6.4, -side_hw(-6.4) - 0.012, 3.0), 0.09, st))
    # service hatch with a round dial between the sponson and the cargo door (sheet)
    out.append(prism_y('svc', chamf(0.55, 0.85, 0.1, -1.25, 3.05), -SY - 0.025, -SY + 0.01, P['main'], 0.008))
    out.append(cyl_y('dial', (-1.05, -SY - 0.04, 2.75), 0.08, 0.03, P['orange'], 16, False))
    # outside service rail along the belt line with orange clamps (sheet), far side plainer
    out.append(tube('rail', [(4.2, -SY - 0.08, 2.33), (-1.95, -SY - 0.08, 2.33)], 0.035, P['steel']))
    for x in (3.9, 2.6, 1.3, 0.0, -1.3):
        out.append(bx('clamp', (x, -SY - 0.07, 2.33), (0.08, 0.1, 0.12), P['orange'], 0.01))
    out.append(tube('rail2', [(4.2, SY + 0.08, 2.33), (-4.9, SY + 0.08, 2.33)], 0.035, P['steel']))
    # stern: big framed rear panel (sheet rear view) + tail lamps
    out.append(prism_x('rear_panel', [(-1.3, 2.5), (1.3, 2.5), (1.3, 3.5), (-1.3, 3.5)], -7.53, -7.49, P['strap'], 0.01))
    out.append(prism_x('rear_inner', [(-1.1, 2.62), (1.1, 2.62), (1.1, 3.38), (-1.1, 3.38)], -7.56, -7.53, P['main'], 0.01))
    for sg in (1, -1): out.append(bx('taillamp', (-7.52, sg * 1.5, 3.56), (0.06, 0.22, 0.09), P['redc'], 0.0))
    for x in (4.6, -5.3):
        for sg in (1, -1): out.append(bx('lifteye', (x, sg * 1.2, 4.8), (0.16, 0.06, 0.12), P['orange'], 0.01))
    if L['name']:
        nm = P['cream']
        out.append(text('name1', 'Long Road', (0.25, -SY - 0.015, 3.3), 0.26, nm, shear=0.25))
        for i, (x, z, k, r) in enumerate(((3.9, 1.65, 'hand_r', 10), (4.12, 1.82, 'hand_y', -15), (3.85, 2.0, 'hand_b', 20),
                                           (4.15, 2.12, 'hand_g', -5), (4.0, 1.5, 'hand_y', 30))):
            out += handprint(P[k], x, z, r)
        out.append(prism_y('patch', chamf(0.8, 0.42, 0.08, 2.5, 1.95), -SY - 0.018, -SY, emat('ext_patch', '#8db4aa', .6), 0.005))
        out += roof_rack(P)
    return out

def handprint(mat, x, z, rot):
    out = []; y = -SY - 0.016
    R = Matrix.Rotation(math.radians(rot), 4, 'Y')
    def put(o, dx, dz):
        p = R @ Vector((dx, 0, dz)); o.location = (x + p.x, y, z + p.z); o.rotation_euler = (0, math.radians(rot), 0)
    o = cyl_y('palm', (0, 0, 0), 0.05, 0.004, mat, 12, False); o.scale = (1.0, 1.0, 1.15); put(o, 0, 0); out.append(o)
    for dx, dz, L_ in ((-0.045, 0.07, 0.05), (-0.017, 0.085, 0.06), (0.012, 0.085, 0.058), (0.04, 0.07, 0.048), (0.06, 0.0, 0.04)):
        f = bx('finger', (0, 0, 0), (0.018, 0.004, L_), mat, 0.0); put(f, dx, dz); out.append(f)
    for o in out: o['decal'] = 1
    return out

def roof_rack(P):
    """Long Road: tube roof rack over the spine ahead of the saddle with the family's crates and bags."""
    out = []; zr = 4.8; zt = 5.22
    for sg in (1, -1):
        out.append(tube('rack', [(4.9, sg * 1.0, zr), (4.9, sg * 1.0, zt), (1.0, sg * 1.0, zt), (1.0, sg * 1.0, zr)], 0.03, P['steel']))
    for x in (4.9, 3.6, 2.3, 1.0):
        out.append(tube('rackx', [(x, -1.0, zt), (x, 1.0, zt)], 0.025, P['steel']))
    for (x, y, sx, sy, sz, k) in ((4.3, -0.42, 0.8, 0.65, 0.45, 'crate'), (4.3, 0.45, 0.65, 0.55, 0.38, 'crate'), (3.2, 0.2, 0.55, 1.3, 0.32, 'strap'),
                                  (1.5, -0.45, 0.5, 0.42, 0.5, 'redc')):
        out.append(bx('cargo', (x, y, zt + sz / 2 + 0.03), (sx, sy, sz), P[k], 0.04))
    out.append(cyl_y('roll', (2.3, 0.0, zt + 0.22), 0.19, 1.8, P['canvas'], 14))
    return out

def build(liv='factory', tilt=0.0, gear_out=1.0, ramp=1.0, ladder=True):
    """whole exterior. returns (hull, cutters, objs)."""
    P = mats(liv)
    h = hull(P, liv); cs = cutters(); bool_cut(h, cs)
    objs = [h]
    objs += straps(P); objs += spine(P); objs += winglets_and_pods(P, tilt); objs += gear(P, gear_out)
    objs += crew_door(P, ladder and gear_out > 0.5); objs += big_window_outside(P); objs += cargo_door(P, ramp); objs += details(P, liv)
    # straps must not cover the openings: cut them with the same cutters
    for o in objs:
        if o.name.startswith('strap'): bool_cut(o, cs)
    return h, cs, objs
