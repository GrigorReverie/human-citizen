# Brask T-20 "Bunkhouse": interior from the shared Brask Heavy Works kit (kits 1 + 2 + props), adapter ribs to the unique hull,
# and the <=20 % ship-unique pieces (cockpit, galley booth, side-hold door wall).
import bpy, bmesh, math
from mathutils import Vector, Matrix
import klib
from klib import M, link
import parts7 as P7
import parts8 as P8          # registers kit 2 into P7.MODULES
import parts as P1, parts2, parts3, parts6
import t22_ext as E
from t22_ext import FLOOR, LIN, CEIL, CUT, FRX

parts2.wall = lambda *a, **k: None          # props were drawn against an older wall; the kit lining replaces it
parts6.hull_bay = lambda *a, **k: None
parts3.hull_bay = lambda *a, **k: None

LOG = []                                      # (class, name, n_objects, n_verts)
def fc(k): return FRX(k) - 0.75

def T(x, y, rz=0.0, z=FLOOR):
    return Matrix.Translation((x, y, z)) @ Matrix.Rotation(math.radians(rz), 4, 'Z')

def _new_since(before):
    return [o for o in bpy.data.objects if o not in before]

def place(fn, Mx, cls='kit', name='', tags=(), m=None):
    before = set(bpy.data.objects)
    fn(m or KM[0])
    new = _new_since(before)
    for o in new:
        if o.parent is None: o.matrix_basis = Mx @ o.matrix_basis
        o['cls'] = cls
        for t in tags: o[t] = 1
    nv = sum(len(o.data.vertices) for o in new if o.type == 'MESH' and not o.hide_render)
    LOG.append((cls, name or getattr(fn, '__name__', '?'), len(new), nv))
    return new

def mod(name): return P7.MODULES[name]

def cut_with(objs, cutter, pad=0.0):
    """boolean-cut every object that overlaps the cutter's box; delete the ones fully inside."""
    bpy.context.view_layer.update()
    cb = [cutter.matrix_world @ Vector(v) for v in cutter.bound_box]
    c0 = Vector((min(v.x for v in cb), min(v.y for v in cb), min(v.z for v in cb)))
    c1 = Vector((max(v.x for v in cb), max(v.y for v in cb), max(v.z for v in cb)))
    for o in list(objs):
        if o.name not in bpy.data.objects or o.hide_render or o.type not in ('MESH', 'CURVE', 'FONT'): continue
        bb = [o.matrix_world @ Vector(v) for v in o.bound_box]
        b0 = Vector((min(v.x for v in bb), min(v.y for v in bb), min(v.z for v in bb)))
        b1 = Vector((max(v.x for v in bb), max(v.y for v in bb), max(v.z for v in bb)))
        if any(b1[i] < c0[i] or b0[i] > c1[i] for i in range(3)): continue
        if all(b0[i] >= c0[i] - 1e-3 and b1[i] <= c1[i] + 1e-3 for i in range(3)):
            bpy.data.objects.remove(o, do_unlink=True); continue
        if o.type != 'MESH': continue
        b = o.modifiers.new('opening', 'BOOLEAN'); b.object = cutter; b.operation = 'DIFFERENCE'; b.solver = 'EXACT'
        # boolean before bevel so the cut edge stays crisp
        if len(o.modifiers) > 1:
            with bpy.context.temp_override(object=o):
                bpy.ops.object.modifier_move_to_index(modifier='opening', index=0)

def cutter_y(name, pts_xz, y0, y1):
    o = E.prism_y(name, pts_xz, y0, y1, None, 0); o.hide_render = True; o.hide_viewport = True; o['cutter'] = 1; return o

KM = [None]

# ------------------------------------------------------------------ new shared kit piece: the big side window
def H_bigwindow(m):
    """Brask Heavy Works signature: 2-frame hull wall with the big galley window (sill on the 0.9 m rail, head 2.0 m).
    Local kit frame: frame 1 x -0.75..0.75, frame 2 x 0.75..2.25, room face y = 0 facing -y, floor z = 0."""
    before = set(bpy.data.objects)
    mod('H_plain')(m); a = _new_since(before)
    before = set(bpy.data.objects)
    mod('H_plain')(m); b = _new_since(before)
    for o in b:
        if o.parent is None: o.matrix_basis = Matrix.Translation((1.5, 0, 0)) @ o.matrix_basis
    W_, H_, R_, cx, cz = 2.5, 1.1, 0.22, 0.75, 1.45
    lean = math.atan(P7.yl(2.0) / 1.1)
    c = cutter_y('bw_cut', E.rrect(W_, H_, R_, cx, cz), -0.4, 0.9)
    cut_with(a + b, c)
    tilt = Matrix.Translation((0, 0, 0.9)) @ Matrix.Rotation(-lean, 4, 'X') @ Matrix.Translation((0, 0, -0.9))
    parts = []
    tr = E.prism_y('bw_trim', E.rrect(W_ + 0.16, H_ + 0.16, R_ + 0.08, cx, cz), -0.05, 0.0, m['frame'], 0.008)
    tc = cutter_y('bw_tc', E.rrect(W_, H_, R_, cx, cz), -0.4, 0.4); E.bool_cut(tr, [tc]); parts.append(tr)
    rv = E.prism_y('bw_reveal', E.rrect(W_ + 0.04, H_ + 0.04, R_ + 0.02, cx, cz), 0.0, P7.SKIN + 0.03, m['frame_dk'], 0.0)
    rc = cutter_y('bw_rc', E.rrect(W_, H_, R_, cx, cz), -0.4, 0.8); E.bool_cut(rv, [rc]); parts.append(rv)
    parts.append(E.prism_y('bw_glass', E.rrect(W_ + 0.02, H_ + 0.02, R_, cx, cz), 0.30, 0.31, m['glass'], 0.0))
    # bolts on an even 150 mm pitch around the trim
    pts = E.rrect(W_ + 0.08, H_ + 0.08, R_ + 0.04, cx, cz, 6); acc = 1.0; last = pts[0]
    for p in pts:
        acc += math.dist(p, last); last = p
        if acc >= 0.15:
            acc = 0.0; parts.append(E.cyl_y('bw_bolt', (p[0], -0.055, p[1]), 0.011, 0.012, m['steel'], 8, False))
    # sill shelf on the service rail + two orange storm-shutter levers (made for hands)
    parts.append(E.bx('bw_sill', (cx, -0.09, 0.93), (W_ + 0.1, 0.16, 0.035), m['frame'], 0.006))
    for xs in (cx - W_ / 2 - 0.16, cx + W_ / 2 + 0.16):
        parts.append(E.bx('bw_lever', (xs, -0.05, 1.6), (0.035, 0.035, 0.16), m['orange'], 0.006))
    for o in parts:
        o.matrix_basis = tilt @ o.matrix_basis
    # the middle rib becomes a header + sill stub (cut by the window cutter above)
    return dict(family='hull', insert='bigwindow', frames=2, desc='Big side window (maker signature), 2 frames')
P7.MODULES['H_bigwindow'] = H_bigwindow

# ------------------------------------------------------------------ unique pieces
CKZ = 2.0     # raised flight deck in the nose (eye ~3.2 m, sees out through the framed canopy)
def plan_slab(name, pts, z0, z1, mat):
    bm = bmesh.new(); lo = [bm.verts.new((x, y, z0)) for x, y in pts]; hi = [bm.verts.new((x, y, z1)) for x, y in pts]
    n = len(pts)
    for i in range(n):
        j = (i + 1) % n; bm.faces.new((lo[i], lo[j], hi[j], hi[i]))
    bm.faces.new(lo[::-1]); bm.faces.new(hi)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return E.mk(name, bm, mat)

def cockpit(m):
    """single-seat flight deck in the traced nose: raised deck + step, dash under the windscreen, side consoles."""
    out = []
    z = CKZ
    deck = [(5.75, -1.7), (6.75, -1.3), (7.3, -1.0), (7.3, 1.0), (6.75, 1.3), (5.75, 1.7)]
    out.append(plan_slab('ck_floor', deck, z - 0.1, z, m['frame_dk']))
    out.append(E.prism_y('ck_riser', [(5.73, FLOOR), (5.77, FLOOR), (5.77, z), (5.73, z)], -1.7, 1.7, m['panel'], 0.0))
    out.append(E.prism_y('ck_step', [(5.5, FLOOR), (5.76, FLOOR), (5.76, FLOOR + 0.28), (5.5, FLOOR + 0.28)], -1.25, -0.25, m['frame_dk'], 0.01))
    out.append(E.bx('ck_stepedge', (5.51, -0.75, FLOOR + 0.28), (0.03, 1.0, 0.02), m['orange'], 0.0))
    out.append(E.bx('ck_deckedge', (5.76, 0, z), (0.03, 3.4, 0.02), m['orange'], 0.0))
    dash = [(6.85, z), (7.3, z), (7.3, z + 0.55), (7.1, z + 0.72), (6.92, z + 0.66), (6.8, z + 0.45)]
    out.append(E.prism_y('ck_dash', dash, -0.85, 0.85, m['frame'], 0.02))
    for yc, mat in ((-0.42, 'scr_a'), (0.42, 'scr_a'), (0.0, 'scr_g')):
        sc = E.bx('ck_screen', (6.9, yc, z + 0.6), (0.04, 0.34, 0.22), m[mat] if mat in m else m['lamp'], 0.0)
        sc.rotation_euler = (0, math.radians(-30), 0); out.append(sc)
    out.append(E.bx('ck_stick', (6.65, 0.0, z + 0.42), (0.05, 0.05, 0.38), m['frame_dk'], 0.01))
    out.append(E.bx('ck_knob', (6.65, 0.0, z + 0.64), (0.08, 0.08, 0.08), m['orange'], 0.01))
    for sg in (1, -1):
        prof = [(sg * 0.7, z), (sg * 1.25, z), (sg * 1.25, z + 0.85), (sg * 0.9, z + 0.85), (sg * 0.7, z + 0.65)]
        out.append(E.prism_x('ck_side', prof, 5.85, 6.75, m['panel'], 0.015))
        for k in range(2):
            out.append(E.bx('ck_sw', (6.05 + k * 0.4, sg * 1.05, z + 0.87), (0.28, 0.25, 0.04), m['frame_dk'], 0.005))
        out.append(E.bx('ck_thr', (6.5, sg * 0.82, z + 0.78), (0.14, 0.06, 0.14), m['orange'] if sg < 0 else m['frame_dk'], 0.01))
    return out

def B_shelf_empty(m):
    """kit 2 shelf, empty state (the hold ships empty: cargo comes from missions)."""
    box = P8.box
    for x in (-.62, .62): box(.05, .45, 1.9, (x, -.23, .95), m['frame'], bevel=.006)
    for z in (.32, 1.0, 1.68):
        box(1.24, .45, .03, (0, -.23, z), m['frame_dk'], bevel=.004)
        box(1.24, .02, .05, (0, -.45, z + .01), m['frame'], bevel=.004)
    return dict(family='builtin', desc='Shelf, empty')
P7.MODULES['B_shelf_empty'] = B_shelf_empty

def booth(m):
    """galley booth at the big window: two benches facing over a table, seats four (unique 20 %)."""
    out = []; z = FLOOR; y0, y1 = -LIN, -0.8
    cush = m['canvas']; frame = m['frame']
    for (xa, xb, back) in ((3.95, 3.35, 3.95), (1.05, 1.65, 1.05)):
        lo, hi = min(xa, xb), max(xa, xb)
        out.append(E.prism_y('bo_base', E.chamf(hi - lo, 0.42, 0.04, (lo + hi) / 2, z + 0.21), y0, y1, frame, 0.01))
        out.append(E.prism_y('bo_seat', E.chamf(hi - lo - 0.04, 0.1, 0.03, (lo + hi) / 2, z + 0.47), y0 + 0.02, y1 - 0.02, cush, 0.02))
        sgn = 1 if back > 2 else -1
        bk = E.bx('bo_back', (back - sgn * 0.08, (y0 + y1) / 2, z + 0.85), (0.14, y1 - y0 - 0.04, 0.72), cush, 0.03)
        bk.rotation_euler = (0, math.radians(8 * sgn), 0); out.append(bk)
        out.append(E.bx('bo_backframe', (back - sgn * 0.01, (y0 + y1) / 2, z + 0.62), (0.05, y1 - y0, 1.24), frame, 0.008))
    # table on a single pedestal, chamfered top, orange edge clip for 0G (made for hands)
    out.append(E.prism_y('bo_table', E.chamf(1.5, 0.05, 0.02, 2.5, z + 0.74), y0 + 0.05, y1 + 0.05, m['panel'], 0.008))
    out.append(E.bx('bo_ped', (2.5, -1.15, z + 0.36), (0.12, 0.12, 0.72), frame, 0.01))
    out.append(E.bx('bo_foot', (2.5, -1.15, z + 0.02), (0.5, 0.5, 0.04), frame, 0.01))
    out.append(E.bx('bo_clip', (2.5, y1 + 0.04, z + 0.74), (0.2, 0.03, 0.06), m['orange'], 0.005))
    # lived-in: two mugs + ration packs
    for (x, y) in ((2.2, -1.25), (2.85, -1.05)): out.append(E.cyl_y('mug', (x, y, z + 0.82), 0.04, 0.09, m['c3'] if 'c3' in m else frame, 12))
    for o in out:
        if o.name.startswith('mug'): o.rotation_euler = (math.radians(90), 0, 0)
    return out

def adapter_ribs(m, cs):
    """unique hull -> kit: a rib ring at every frame line filling the gap between the hull shell and the kit lining."""
    out = []
    def outer_in(z): return E.hw_at(z) - 0.1
    zs = [1.12, 1.4, FLOOR + 1.4] + [FLOOR + 1.4 + 0.1 * i for i in range(1, 11)] + [CEIL + 0.3]
    def env(z):
        zl = min(max(z - FLOOR, 0.0), 2.4)
        return LIN + P7.SKIN + 0.03 + P7.yl(zl)
    inner = [(min(env(z), outer_in(z) - 0.05), z) for z in zs]
    _, osec = E.sec((0,) + E.FULL)
    outer = [(y - (0.1 if y > 0 else -0.1) * (1 if abs(y) > 0.1 else 0), z + (-0.1 if z > 4.0 else (0.1 if z < 1.2 else 0.0))) for y, z in osec]
    hole = inner + [(-y, z) for y, z in reversed(inner)]
    for k in range(0, 8):
        x = FRX(k)
        bm = bmesh.new()
        def ring(pts, xx): return [bm.verts.new((xx, y, z)) for y, z in pts]
        oa, ob = ring(outer, x - 0.05), ring(outer, x + 0.05)
        ia, ib = ring(hole, x - 0.05), ring(hole, x + 0.05)
        for A, B in ((oa, ob), (ia, ib)):
            n = len(A)
            for i in range(n):
                j = (i + 1) % n; bm.faces.new((A[i], A[j], B[j], B[i]))
        # faces: two flat annuli (bridge outer to inner loops on each side)
        for O_, I_ in ((oa, ia), (ob, ib)):
            e1 = [bm.edges.get((O_[i], O_[(i + 1) % len(O_)])) or bm.edges.new((O_[i], O_[(i + 1) % len(O_)])) for i in range(len(O_))]
            e2 = [bm.edges.get((I_[i], I_[(i + 1) % len(I_)])) or bm.edges.new((I_[i], I_[(i + 1) % len(I_)])) for i in range(len(I_))]
            bmesh.ops.bridge_loops(bm, edges=e1 + e2)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        o = E.mk('adapter_rib', bm, m['frame']); o['cls'] = 'adapter'; o['cutq_hull'] = 1; out.append(o)
        E.bool_cut(o, cs)
    LOG.append(('adapter', 'adapter ribs x8', len(out), sum(len(o.data.vertices) for o in out)))
    return out

def ceiling(m):
    out = []
    out.append(E.bx('ceiling', (-0.5, 0, CEIL + 0.07), (12.0, 3.7, 0.06), m['frame_dk'], 0.0))
    for k in range(0, 8):
        out.append(E.bx('ceil_lamp', (fc(k), 0, CEIL + 0.03), (0.6, 0.18, 0.04), m['lamp'], 0.0))
    for o in out: o['ceiling'] = 1; o['cls'] = 'kit'
    return out

def filler(m, x, face):
    """bulkhead edge filler: closes the wedge between a flat bulkhead (ends at y = +-LIN) and the leaning hull lining."""
    out = []
    for sg in (1, -1):
        pts = [(sg * LIN, FLOOR + 1.4)] + [(sg * (LIN + P7.yl(1.4 + 0.1 * i)), FLOOR + 1.4 + 0.1 * i) for i in range(1, 11)] + [(sg * LIN, CEIL)]
        o = E.prism_x('bh_fill', pts, x - 0.05, x + 0.05, m['frame_dk'], 0.0); o['cls'] = 'adapter'; o['cutq'] = 1; out.append(o)
    return out

# ------------------------------------------------------------------ whole interior
def build(cs, light=True):
    """ROUND 3 layout (2 crew) in the traced 15 m hull, frames FR k at x = 5.5 - 1.5 k, two kit cells across (y -1.5..1.5):
    nose cockpit | FR0-1 vestibule (crew door -y) + washroom (+y) | FR1-3 galley (big window + booth -y, galley +y) |
    FR3-4 crew cabin (one double bunk across the ship) | FR4-5 machinery (walkway -y) | FR5-8 hold (3.4 m side cargo door -y, aft like the sheet) | stern."""
    KM[0] = P8.mats()
    m = KM[0]
    objs = []
    for k in range(0, 8):
        for yc in (-0.75, 0.75):
            f = 'G_plate'
            if k in (5, 6, 7) and yc > 0: f = 'D_tiedown'
            if k == 4: f = 'G_grate'
            objs += place(mod(f), T(fc(k), yc), name=f)
    far = {0: 'H_plain', 1: 'H_vent', 2: 'H_screen', 3: 'H_plain', 4: 'H_svc_PWR', 5: 'H_plain', 6: 'H_worn', 7: 'H_vent'}
    for k, n in far.items():
        objs += place(mod(n), T(fc(k), LIN), name=n, tags=('farwall',))
    objs += place(mod('H_rib'), T(FRX(0), LIN), name='H_rib', tags=('farwall',))
    near = {3: 'H_plain', 4: 'H_svc_CLN'}
    for k, n in near.items():
        objs += place(mod(n), T(fc(k), -LIN, 180), name=n, tags=('cutq',))
    objs += place(mod('H_bigwindow'), T(fc(1), -LIN, 180), name='H_bigwindow', tags=('cutq',))
    objs += place(mod('H_rib'), T(FRX(8), -LIN, 180), name='H_rib', tags=('cutq',))
    cx = (E.CREW[0] + E.CREW[1]) / 2
    ck = cutter_y('crew_lin', E.chamf(E.CREW[1] - E.CREW[0], E.CREW[3] - E.CREW[2], 0.12, cx, (E.CREW[2] + E.CREW[3]) / 2), -2.4, -1.2)
    new = place(mod('H_plain'), T(fc(0), -LIN, 180), cls='unique', name='crew door wall', tags=('cutq',)); cut_with(new, ck); objs += new
    gx = (E.CARGO[0] + E.CARGO[1]) / 2
    cc = cutter_y('cargo_lin', E.chamf(E.CARGO[1] - E.CARGO[0], E.CARGO[3] - E.CARGO[2], 0.15, gx, (E.CARGO[2] + E.CARGO[3]) / 2), -2.4, -1.2)
    for k in (5, 6, 7):
        new = place(mod('H_plain'), T(fc(k), -LIN, 180), cls='unique', name='side hold door wall', tags=('cutq',)); cut_with(new, cc); objs += new
    def bulk(k, yc, n, face, tags=('cutq',)):
        x = FRX(k)
        Mx = T(x + 0.05, yc, 90) if face > 0 else T(x - 0.05, yc, -90)
        return place(mod(n), Mx, name=n, tags=tags)
    for yc, n in ((-0.75, 'O_cabin'), (0.75, 'F_plain')): objs += bulk(0, yc, n, -1)
    objs += bulk(1, 0.75, 'F_plain', -1)
    for yc, n in ((-0.75, 'O_cabin'), (0.75, 'F_plain')): objs += bulk(3, yc, n, -1)
    for yc, n in ((-0.75, 'O_pdoor_open'), (0.75, 'F_svc_HYD')): objs += bulk(4, yc, n, -1)
    for yc, n in ((-0.75, 'O_pdoor_open'), (0.75, 'F_screen')): objs += bulk(5, yc, n, -1)
    for yc, n in ((-0.75, 'F_plain'), (0.75, 'F_svc_PWR')): objs += bulk(8, yc, n, +1)
    for k in (0, 1, 3, 4, 5, 8):
        objs += filler(m, FRX(k), 1)
    # washroom partition (vestibule side) with a cabin door
    objs += place(mod('O_cabin'), T(fc(0), 0.0), name='O_cabin', tags=('cutq',))
    # ---- built-ins + machines (kit 2) and props (kit props)
    objs += place(parts3.p_b_galley, T(2.5, LIN - 0.34), name='p_b_galley')
    objs += place(mod('B_emlocker'), T(0.95, 0.9, -90), name='B_emlocker')
    # crew cabin: ONE double bunk across the ship against FR4 (2 crew), walkway along -y
    objs += place(mod('B_bunks2'), T(FRX(4) + 0.05, 0.04, 90), name='B_bunks2')
    # washroom: head + basin (wet room)
    objs += place(parts6.p_head, T(4.93, LIN - 0.39, 0), name='p_head')
    objs += place(parts6.p_sink, T(FRX(1) + 0.05 + 0.32, 0.55, 90), name='p_sink')
    # machinery bay: cell rack on the far side, walkway kept free on -y
    objs += place(mod('M_cellrack'), T(fc(4), LIN - 0.4), name='M_cellrack')
    # hold (EMPTY: cargo only comes with missions): tool board, empty shelf, suit rack by the big door, fire point
    objs += place(mod('B_toolboard'), T(fc(5), LIN), name='B_toolboard')
    objs += place(mod('B_shelf_empty'), T(fc(6), LIN), name='B_shelf_empty')
    objs += place(mod('B_suitrack'), T(FRX(5) - 0.05, 0.75, -90), name='B_suitrack')
    objs += place(mod('B_firepoint'), T(FRX(8) + 0.05, 0.75, 90), name='B_firepoint')
    # ---- unique: cockpit + galley booth
    ck_objs = cockpit(m)
    seats = place(lambda mm: P1.seat(mm, False), T(6.3, 0.0, 90, CKZ), cls='kit', name='pilot seat')
    for o in ck_objs: o['cls'] = 'unique'
    LOG.append(('unique', 'cockpit', len(ck_objs), sum(len(o.data.vertices) for o in ck_objs if o.type == 'MESH')))
    bo = booth(m)
    for o in bo: o['cls'] = 'unique'
    LOG.append(('unique', 'galley booth', len(bo), sum(len(o.data.vertices) for o in bo if o.type == 'MESH')))
    objs += ck_objs + seats + bo
    objs += adapter_ribs(m, cs)
    objs += ceiling(m)
    if light: objs += lights()
    return objs

def lights():
    out = []
    for (x, y, e, s) in ((6.4, 0, 50, 1.0), (4.75, -0.75, 50, 1.0), (4.75, 0.75, 25, 0.8), (2.5, -1.0, 110, 1.4), (2.5, 0.9, 60, 1.0),
                         (0.25, -0.4, 60, 1.0), (-1.25, 0, 40, 1.0), (-3.2, 0, 220, 2.0), (-5.6, 0, 180, 1.8)):
        L = bpy.data.lights.new('lamp', 'AREA'); L.energy = e; L.size = s; L.color = (1.0, 0.78, 0.52)
        o = bpy.data.objects.new('ilamp', L); o.location = (x, y, CEIL - 0.05); link(o); o['ilamp'] = 1; out.append(o)
    return out

def report():
    tot = {}
    for cls, n, no, nv in LOG:
        t = tot.setdefault(cls, [0, 0, 0]); t[0] += 1; t[1] += no; t[2] += nv
    return tot
