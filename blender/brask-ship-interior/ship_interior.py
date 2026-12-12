# Brask whole-ship interior cutaway (round 1, 2026-12-11), "Painted + thin lines".
# The round 14 hull at the landing heading, framed exactly like the parked picture (P14: camera GC, target (-1.5, 0, 5.0),
# ortho 78 m, 1600 x 1130 aspect), roof and near side lifted off at the upper deck. Inside: the approved rooms (galley +
# mess, med bay: galley_pc.py; hold + flight deck: look_pc.py) in their real places, everything not designed yet as RED
# kit parts. Closed-ship light: an uncut hidden copy of the hull keeps the sun out; only hidden ceiling/near-wall lamps,
# the portholes, the cockpit glass and the open ramp light the inside.
#   blender -b --factory-startup -P ship_interior.py -- up <outdir> [fast] [cpu] [w=4000] [blend]
# Writes <outdir>/ship_cut_up.png (RGBA, transparent background) + ship_cut_up.json (room labels in pixels).
import sys, os, json, math
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
LEVEL = ARGS[0] if ARGS else "up"
OUT = ARGS[1] if len(ARGS) > 1 else os.path.join(HERE, "out"); os.makedirs(OUT, exist_ok=True)
FAST = "fast" in ARGS
RW = int(next((a[2:] for a in ARGS if a.startswith("w=")), "1000" if FAST else "4000"))
import bpy, bmesh
from mathutils import Vector, Matrix
from bpy_extras.object_utils import world_to_camera_view

bpy.ops.wm.read_homefile(use_empty=True)
sc = bpy.context.scene
coll = bpy.data.collections.new("noink"); sc.collection.children.link(coll)
sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'
if "cpu" not in ARGS:
    try:
        cp = bpy.context.preferences.addons['cycles'].preferences; cp.compute_device_type = 'OPTIX'; cp.get_devices()
        for dv in cp.devices: dv.use = dv.type == 'OPTIX'
        if any(dv.use for dv in cp.devices): sc.cycles.device = 'GPU'
        print("GPU:", [dv.name for dv in cp.devices if dv.use], flush=True)
    except Exception as e: print("GPU setup failed, CPU:", e, flush=True)
sc.cycles.samples = 12 if FAST else 96; sc.cycles.use_denoising = True; sc.cycles.max_bounces = 4
world = bpy.data.worlds.new("w"); sc.world = world; world.use_nodes = True
sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", 'SUN')); sc.collection.objects.link(sun)
cd = bpy.data.cameras.new("cam"); cd.type = 'ORTHO'; cd.clip_end = 600
cam = bpy.data.objects.new("cam", cd); sc.collection.objects.link(cam); sc.camera = cam

import kit, a2, paint_look
from kit import loft, box, beam, _obj, mat
kit.MATS.clear(); P = kit.palette()
P.update(floor=mat("floor", (0.42, 0.42, 0.41)), sect=mat("sect", (0.13, 0.115, 0.105), 0.9), wall=mat("wallpanel", (0.60, 0.61, 0.60)),
         grate=mat("grate", (0.20, 0.205, 0.21), 0.5))
RED = mat("placeholder_red", (0.80, 0.07, 0.05), 0.6)
import art; ARTM = art.mats()   # before the kit: both name a material "crate"
import rooms as R          # galley + med bay (approved), kit helpers, materials
import parts as P1m, parts2 as P2m, parts3 as P3
paint_look.SKIP.update({"placeholder_red"})

F1, F2, C1 = 2.4, 5.4, 5.1
CEIL = R.CEIL                       # 2.45 clear height at the crown (kit PROF)
TOPZ = F2 + CEIL + 0.1              # roof cut, the same in every room (the galley's crown cut)
WAIST = 1.2; YCUT = 0.3             # near walls (y < YCUT) cut to waist height
GC = Vector((-math.cos(math.radians(35)) * math.cos(math.radians(45)), -math.cos(math.radians(35)) * math.sin(math.radians(45)), math.sin(math.radians(35))))
DZ = a2.LIFT - a2.KNEEL_F
KEEP = {"sun", "cam"}

# ------------------------------------------------------------------ team layout (blueprint v2 + approved rooms), upper deck
# x along the ship (nose +x), metres, pre-lift. Rooms marked done are built from approved work, todo = red placeholders.
GALLEY = (-12.0, -2.0); MED = (0.8, 4.0); FD = (19.0, 28.0)
CABIN = (-1.85, 0.65); CREW = (4.15, 12.2); LIFTR = (12.2, 19.0)
LIFT_X, LIFT_W = 16.5, 2.2
YN, YF = R.YN, R.YF                 # corridor wall / far wall of the hull rooms
ROOM_CUTS = [(GALLEY[0] - 0.3, GALLEY[1] + 0.3), (MED[0] - 0.3, MED[1] + 0.3)]   # these spans use the rooms' own hull skin + ribs
LABELS = []   # (key, name, status, (x, y, z) pre-lift)
def label(key, name, status, x, y, z): LABELS.append((key, name, status, (x, y, z)))

# ------------------------------------------------------------------ hull rings (nose-aware: the round 14 'point' nose)
def rings3():
    Rr = [[(x, y, z) for y, z in r] for x, r in a2.HULL_SECS[:-1]] + [list(r) for r in a2.NOSE_VARIANTS[a2.NOSE]]
    a, b = Rr[-2], Rr[-1]; xs = 27.6; sl = []
    for pa, pb in zip(a, b):
        t = (xs - pa[0]) / (pb[0] - pa[0]); sl.append((xs, pa[1] + (pb[1] - pa[1]) * t, pa[2] + (pb[2] - pa[2]) * t))
    return Rr[:-1] + [sl, b]
PLANAR = [(r[0][0], [(p[1], p[2]) for p in r]) for r in rings3() if all(abs(p[0] - r[0][0]) < 1e-6 for p in r)]
def ring_at(x):
    S = PLANAR
    for (x0, r0), (x1, r1) in zip(S, S[1:]):
        if x0 <= x <= x1:
            t = (x - x0) / (x1 - x0); return [(a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t) for a, b in zip(r0, r1)]
    return S[0][1] if x < S[0][0] else S[-1][1]
R.ring_at = ring_at   # rooms use the same nose-aware hull (identical to a2.ALL_SECS aft of x 21.5)

def offset_ring(pts, t): return R.offset_ring(pts, t)
def hull_loft(name, m, bevel): return a2.loft3(name, rings3(), m, bevel)
def inner_loft(name):
    out = []
    for r in rings3():
        x = r[0][0]
        if any(abs(p[0] - x) > 1e-6 for p in r) or x >= 28.0: continue
        out.append([(max(x, a2.TAIL_X + 0.25), y, z) for y, z in offset_ring([(p[1], p[2]) for p in r], 0.25)])
    return a2.loft3(name, out, None, 0.0)
def inner_y(x, z, lin=0.28):
    r = offset_ring(ring_at(x), lin); best = 0
    for (y0, z0), (y1, z1) in zip(r, r[1:] + r[:1]):
        if (z0 - z) * (z1 - z) <= 0 and z0 != z1: best = max(best, y0 + (y1 - y0) * (z - z0) / (z1 - z0))
    return best

def prism(name, poly_yz, x0, x1):
    bm = bmesh.new()
    a = [bm.verts.new((x0, y, z)) for y, z in poly_yz]; b = [bm.verts.new((x1, y, z)) for y, z in poly_yz]
    n = len(a)
    for i in range(n):
        j = (i + 1) % n; bm.faces.new((a[i], a[j], b[j], b[i]))
    bm.faces.new(list(reversed(a))); bm.faces.new(b); bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    o = _obj(name, bm, P['sect'], 0.0); o.hide_render = True; o.display_type = 'WIRE'; return o
def box_cut(name, x0, x1, y0, y1, z0, z1): return prism(name, [(y0, z0), (y1, z0), (y1, z1), (y0, z1)], x0, x1)
def boolean(o, cutter, op='DIFFERENCE'):
    md = o.modifiers.new(cutter.name, 'BOOLEAN'); md.operation = op; md.solver = 'EXACT'; md.object = cutter
    try: md.material_mode = 'TRANSFER'
    except Exception: pass
def span_of(me):
    return max((max(v.co[i] for v in me.vertices) - min(v.co[i] for v in me.vertices)) for i in range(3)) if len(me.vertices) else 999
def apply_one(o, c, op='DIFFERENCE'):
    """apply one boolean; skip it if the result blows up."""
    boolean(o, c, op); bpy.context.view_layer.update(); dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(o.evaluated_get(dg)); o.modifiers.clear()
    if span_of(me) > 70 or len(me.vertices) == 0: print("skip cutter", c.name, "on", o.name, flush=True); return False
    o.data = me; return True
def is_open(o):
    bm = bmesh.new(); bm.from_mesh(o.data); r = any(not e.is_manifold for e in bm.edges); bm.free(); return r
def wbox(o):
    cs = [o.matrix_world @ Vector(c) for c in o.bound_box]
    return Vector((min(c.x for c in cs), min(c.y for c in cs), min(c.z for c in cs))), Vector((max(c.x for c in cs), max(c.y for c in cs), max(c.z for c in cs)))
NX0, NX1, NZ1 = 21.0, 28.5, 6.55       # the nose roof drops below TOPZ: sloped roof cut over the flight deck
def topz(x): return TOPZ if x <= NX0 else max(NZ1, TOPZ + (NZ1 - TOPZ) * (x - NX0) / (NX1 - NX0))
def gone(c): return c.z > topz(c.x) or (c.z > F2 + WAIST and c.y < YCUT)
def slope_bisect(o):
    """open meshes over the flight deck: cut along the sloped nose roof plane (whole bars, not just face centres)."""
    n = Vector((TOPZ - NZ1, 0, NX1 - NX0)).normalized(); p0 = Vector((NX0, 0, TOPZ))
    mi = o.matrix_world.inverted(); pl = mi @ p0; nl = (mi.to_3x3() @ n).normalized()
    bm = bmesh.new(); bm.from_mesh(o.data)
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=pl, plane_no=nl, clear_outer=True)
    bm.to_mesh(o.data); bm.free()
def nose_cutter():
    bm = bmesh.new(); pts = [(NX0 - 0.01, TOPZ), (NX1, NZ1), (40, NZ1), (40, 40), (NX0 - 0.01, 40)]
    a = [bm.verts.new((x, -20, z)) for x, z in pts]; b = [bm.verts.new((x, 20, z)) for x, z in pts]
    for i in range(len(pts)):
        j = (i + 1) % len(pts); bm.faces.new((a[i], a[j], b[j], b[i]))
    bm.faces.new(list(reversed(a))); bm.faces.new(b); bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    o = _obj("cut_noseroof", bm, P['sect'], 0.0); o.hide_render = True; return o
def dollhouse_obj(o, dh):
    """cut one object: skip it when it is wholly kept, delete it when wholly gone, else boolean (open meshes: drop faces)."""
    lo, hi = wbox(o)
    if lo.y > 2.5 and not o.name.startswith(("C_", "I_")): return     # far-side wings, struts, pods, bays stay whole
    if hi.x > NX0 and hi.z > topz(min(hi.x, NX1)) and lo.z > F2 + WAIST and lo.y >= YCUT and not is_open(o): apply_one(o, NOSEC[0]); return
    if hi.z <= F2 + WAIST + 1e-3 or (lo.y >= YCUT and hi.z <= TOPZ + 1e-3): return
    if lo.z >= TOPZ or (lo.z >= F2 + WAIST and hi.y <= YCUT): bpy.data.objects.remove(o, do_unlink=True); return
    if hi.x > NX0 and hi.z > topz(min(hi.x, NX1)) and not is_open(o): apply_one(o, NOSEC[0])
    if is_open(o):
        if hi.x > NX0: slope_bisect(o)
        bm = bmesh.new(); bm.from_mesh(o.data); mw = o.matrix_world
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if gone(mw @ f.calc_center_median())], context='FACES'); bm.to_mesh(o.data); bm.free()
    else:
        if not apply_one(o, dh):
            bm = bmesh.new(); bm.from_mesh(o.data); mw = o.matrix_world
            bmesh.ops.delete(bm, geom=[f for f in bm.faces if gone(mw @ f.calc_center_median())], context='FACES'); bm.to_mesh(o.data); bm.free()

NOSEC = [None]
def ghost(o, shrink=0.03):
    g = o.copy(); g.data = o.data.copy(); g.modifiers.clear(); g.name = o.name + "_ghost"; coll.objects.link(g); g.visible_camera = False
    bm = bmesh.new(); bm.from_mesh(g.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.normal_update()
    for v in bm.verts: v.co -= v.normal * shrink
    bm.to_mesh(g.data); bm.free(); return g

# ------------------------------------------------------------------ red placeholders: kit parts we expect to use, painted red
def red_place(fn, x, y, rotz=0.0, z=None):
    new = R.kit_place(fn, x, y, rotz, z)
    for o in new:
        if o.type in ('MESH', 'CURVE') and o.data:
            o.data.materials.clear(); o.data.materials.append(RED)
    return new
def red_box(name, c, s, bevel=0.04):
    return box(name, c, s, RED, bevel)

# ------------------------------------------------------------------ structure between the rooms (pre-lift, cut by the dollhouse)
def structure():
    clip, free = [], []
    # main deck floor (seen in the hold), upper deck floor between the approved rooms, hole for the lift shaft
    clip.append(box("I_floor1", (-0.8, 0, F1 - 0.15), (42.4, 16, 0.3), P['floor'], 0.0))
    def floor2(x0, x1, y0=-9, y1=9, nm="I_floor2"):
        clip.append(box(f"{nm}_{x0}", ((x0 + x1) / 2, (y0 + y1) / 2, F2 - 0.15), (x1 - x0, y1 - y0, 0.3), P['floor'], 0.0))
    floor2(GALLEY[1] + 0.3, MED[0] - 0.3)
    floor2(MED[1] + 0.3, LIFT_X - LIFT_W / 2); floor2(LIFT_X + LIFT_W / 2, FD[0])
    floor2(LIFT_X - LIFT_W / 2, LIFT_X + LIFT_W / 2, -9, -LIFT_W / 2, "I_fl2a"); floor2(LIFT_X - LIFT_W / 2, LIFT_X + LIFT_W / 2, LIFT_W / 2, 9, "I_fl2b")
    # forward edge of the double-height hold: deep frame under the galley deck (the low forward hold runs on under it)
    free.append(box("I_holdlintel", (-12.45, 0, F2 - 0.45), (0.4, 13.0, 0.6), R.M['rib'], 0.02))
    return clip, free

def lined_wall_x(name, x, y0, y1, top, door=None):
    """transverse wall (seen face-on from aft): ship lining on the aft face, near part cut at waist, door opening."""
    t = 0.3; parts = []
    segs = [(y0, y1)]
    if door:
        yc, w = door; segs = [(y0, yc - w / 2), (yc + w / 2, y1)]
    for i, (a, b) in enumerate(segs):
        for (p, q, zt) in ((a, min(b, YCUT), WAIST), (max(a, YCUT), b, top)):
            if q - p < 0.05: continue
            R.keep(box(f"{name}{i}_{p:.1f}", (x, (p + q) / 2, F2 + zt / 2), (t, q - p, zt), R.KM['panel'], 0.0))
            R.keep(box(f"{name}{i}_{p:.1f}cap", (x, (p + q) / 2, F2 + zt + 0.015), (t + 0.01, q - p, 0.03), R.M['sect'], 0.0))
            R.lining(f"{name}L{i}_{p:.1f}", 'x', x - t / 2, -1, p, q, zt, frames=tuple(u for u in (-0.75, 0.75, 2.25, 3.75, 5.25) if p + 0.2 < u < q - 0.2))
    if door:
        yc, w = door
        R.keep(box(f"{name}_head", (x, yc, F2 + 2.2 + (top - 2.2) / 2), (t, w, top - 2.2), R.KM['panel'], 0.0)) if yc - w / 2 > YCUT else None
        R.keep(box(f"{name}_sill", (x, yc, F2 + 0.1), (t + 0.04, w, 0.2), R.M['rib'], 0.01))

def corridor(x0, x1, gaps=()):
    """corridor walls (both low, under the waist cut) with the same lining, grating lane, grab rail."""
    R.low_wall(f"cw_{x0}", x0, x1, YN - 0.15, YN, gaps=gaps)
    R.low_wall(f"cw2_{x0}", x0, x1, -3.55, -3.4, h=1.2)
    R.lining(f"cwL_{x0}", 'y', YN - 0.15, -1, x0, x1, 1.2, gaps=tuple((g - w / 2, g + w / 2) for g, w in gaps))
    R.lining(f"cw2L_{x0}", 'y', -3.55, -1, x0, x1, 1.2)
    R.grate_strip(f"cwg_{x0}", x0 + 0.1, x1 - 0.1, -3.3, YN - 0.2, F2 + 0.005, 0.5)

def far_lining(name, x0, x1):
    """placeholder rooms still get the ship's far-wall lining (kit PROF profile) so every wall reads as ship."""
    sv = (R.RX0, R.RX1, R.RIBS, R.BAYS)
    R.RX0, R.RX1 = x0, x1; R.RIBS = [x0 + 0.75 + 1.5 * i for i in range(int((x1 - x0) / 1.5))]
    R.far_wall()
    R.RX0, R.RX1, R.RIBS, R.BAYS = sv

def placeholders():
    """everything not designed yet, as red kit parts in its blueprint slot."""
    # captain's cabin (between galley and med bay): bunk on the far wall, locker, desk stand-in
    far_lining("cabin", CABIN[0], CABIN[1])
    red_place(P1m.p_bunk, (CABIN[0] + CABIN[1]) / 2, R.KOFF + 0.05)
    red_place(P1m.p_locker, CABIN[1] - 0.6, 1.0, -90)
    red_box("I_cabdesk", (CABIN[0] + 0.5, 1.6, F2 + 0.4), (0.8, 1.3, 0.8))
    label("cabin", "Captain's cabin", "todo", (CABIN[0] + CABIN[1]) / 2, 2.4, F2 + 0.1)
    # crew quarters: crew pod (4 bunks) on the far wall + a double bunk + lockers = 6 berths (hot bunking, 2 watches)
    far_lining("crew", CREW[0], CREW[1])
    red_place(P1m.p_crewpod, 7.4, inner_y(7.4, F2 + 1.2, 0.32) - 1.25)
    red_place(P1m.p_bunk, 11.1, inner_y(11.1, F2 + 1.2, 0.32) - 0.42)
    for i, x in enumerate((5.0, 6.1)): red_place(P1m.p_locker, x, 0.2, 180)
    label("crew", "Crew quarters", "todo", 8.2, 1.4, F2 + 0.1)
    # lift + suit room: lift shaft to the ground and the roof airlock, emergency suit lockers
    far_lining("lift", LIFTR[0], LIFTR[1])
    hw = LIFT_W / 2
    for sx in (-1, 1):
        for sy in (-1, 1):
            R.keep(red_box(f"I_liftpost{sx}{sy}", (LIFT_X + sx * (hw + 0.06), sy * (hw + 0.06), F2 + CEIL / 2), (0.12, 0.12, CEIL), 0.0))
    R.keep(red_box("I_liftcar", (LIFT_X, 0, F2 - 0.06), (LIFT_W - 0.1, LIFT_W - 0.1, 0.12), 0.0))
    for i, x in enumerate((13.2, 14.3, 18.0)): red_place(P1m.p_locker, x, inner_y(x, F2 + 1.0, 0.32) - 0.35)
    label("lift", "Lift + suit room", "todo", LIFT_X, 2.2, F2 + 0.1)
    # port side bay (near blister): component cradle + sled stand-ins
    red_place(P1m.p_cradle, -7.5, -5.6, 90)
    red_place(P1m.p_sled, -4.2, -5.4, 0)
    label("bay", "Side bay (port)", "todo", -6.0, -5.6, F2 + 0.1)

# ------------------------------------------------------------------ hold (look_pc.build_hold minus cargo: the hold starts empty)
def hold_contents():
    x0, lin = -22.0, 0.32
    YW = inner_y(-16.0, 6.0, lin)
    # hull frames (ribs) in the double-height aft part
    bm = bmesh.new()
    for x in [-21.9 + 1.5 * i for i in range(7)]:
        r0 = offset_ring(ring_at(x), 0.25 - 0.02); r1 = offset_ring(ring_at(x), 0.25 + 0.28)
        R.annulus(bm, [x - 0.16, x + 0.16], lambda _x, r=r1: r, lambda _x, r=r0: r)
    rb = _obj("hold_ribs", bm, R.M['rib'])
    cs = [box_cut("hc_top", -40, 40, -20, 20, TOPZ, 30), box_cut("hc_near", -40, 40, -20, YCUT, F2 + WAIST, 30), box_cut("hc_low", -40, 40, -20, 20, -5, F1 + 0.15)]
    for c in cs: apply_one(rb, c)
    for c in cs: bpy.data.objects.remove(c, do_unlink=True)
    R.keep(rb)
    for y in (-3.0, -1.0, 1.0, 3.0):   # flush tie-down rails
        R.keep(box(f"tdr{y}", (-17.0, y, F1 + 0.008), (9.6, 0.07, 0.016), R.M['rib'], 0.0))
    R.keep(box("hingebeam", (x0 - 0.05, 0, F1 - 0.12), (0.3, 8.6, 0.24), R.M['rib'], 0.02))
    R.keep(box("rampsill", (x0 + 0.1, 0, F1 + 0.01), (0.2, 8.4, 0.03), R.M['yellow'], 0.0))
    # far wall: conduits + cable tray along the lining
    R.pipe("ow1", [(x0 + 0.3, YW - 0.12, 7.6), (-12.3, YW - 0.12, 7.6)], 0.10, R.M['pipeB'])
    R.pipe("ow2", [(x0 + 0.3, YW - 0.3, 7.85 - 0.1), (-12.3, YW - 0.3, 7.85 - 0.1)], 0.07, R.M['pipeR'])
    R.pipe("ow3", [(x0 + 0.3, YW - 0.08, 4.0), (-12.3, YW - 0.08, 4.0)], 0.06, R.M['pipeS'])
    R.pipe("ow4", [(x0 + 0.3, YW - 0.08, 4.22), (-12.3, YW - 0.08, 4.22)], 0.05, R.M['pipeR'])
    R.keep(box("tray", (-17.0, YW - 0.45, 4.75), (9.4, 0.5, 0.06), R.M['rib'], 0.0))
    for i in range(7):
        R.pipe(f"cab{i}", [(x0 + 0.6, YW - 0.63 + i * 0.06, 4.81), (-12.4, YW - 0.63 + i * 0.06, 4.81)], 0.025, R.M['cable'], 6)
    # far catwalk at the upper deck level, rail, ladder down at the stern
    cy0 = YW - 2.0; cxa, cxb = -21.6, -12.2
    R.keep(box("cw", ((cxa + cxb) / 2, cy0 + 1.0, F2 - 0.1), (cxb - cxa, 2.0, 0.12), R.M['grate'], 0.0))
    for i in range(int((cxb - cxa) / 0.5) + 1):
        R.keep(box(f"cwb{i}", (cxa + i * 0.5, cy0 + 1.0, F2 - 0.03), (0.04, 2.0, 0.03), R.M['rib'], 0.0))
    R.keep(box("cw_edge", ((cxa + cxb) / 2, cy0, F2 - 0.15), (cxb - cxa, 0.1, 0.25), R.M['yellow'], 0.0))
    for i in range(7):
        x = cxa + i * 1.5
        R.keep(box(f"cwp{i}", (x, cy0 + 0.05, F2 + 0.55), (0.06, 0.06, 1.1), R.M['rib'], 0.0))
        R.keep(box(f"cwbr{i}", (x, cy0 + 0.95, F2 - 0.45), (0.1, 1.8, 0.12), R.M['rib'], 0.0))
    R.pipe("cwrail", [(cxa, cy0 + 0.05, F2 + 1.08), (cxb, cy0 + 0.05, F2 + 1.08)], 0.035, R.M['yellow'], 8)
    R.pipe("cwrail2", [(cxa, cy0 + 0.05, F2 + 0.6), (cxb, cy0 + 0.05, F2 + 0.6)], 0.025, R.M['rib'], 8)
    for s in (0, 1):
        R.pipe(f"lad{s}", [(-21.3, cy0 - 0.3 + s * 0.55, F1), (-21.3, cy0 - 0.3 + s * 0.55, F2 + 1.0)], 0.03, R.M['yellow'], 8)
    for i in range(10):
        R.pipe(f"ladr{i}", [(-21.3, cy0 - 0.3, F1 + 0.3 + i * 0.3), (-21.3, cy0 + 0.25, F1 + 0.3 + i * 0.3)], 0.02, R.M['rib'], 6)
    # upper porthole row over the catwalk (far side)
    ports = []
    for x in (-19.65, -16.65, -13.65):
        z = F2 + 1.3; r = 0.36; yi = inner_y(x, z, 0.25)
        bpy.ops.mesh.primitive_torus_add(major_radius=r + 0.05, minor_radius=0.06, location=(x, yi - 0.02, z), rotation=(math.pi / 2, 0, 0))
        t = bpy.context.object; t.data.materials.append(R.M['rib']); R.keep(t)
        bpy.ops.mesh.primitive_cylinder_add(radius=r, depth=0.02, vertices=24, location=(x, yi + 0.05, z), rotation=(math.pi / 2, 0, 0))
        g = bpy.context.object; g.data.materials.append(R.M['glass']); R.keep(g)
        for k in range(4):
            a = k * math.pi / 2 + math.pi / 4
            R.keep(box(f"hp{x}_{k}", (x + math.cos(a) * (r + 0.05), yi - 0.06, z + math.sin(a) * (r + 0.05)), (0.05, 0.03, 0.05), R.M['yellow'], 0.0))
        ports.append(Vector((x, yi, z)))
    R.room_panel("hpanel", (-21.2, YW - 0.04, F1 + 1.4), (0, -1))
    R.fire_station("hfireA", (-19.0, YW - 0.06, F1 + 1.3))
    for i in range(9):
        R.keep(box(f"lane{i}", (-21.4 + i * 1.1, 1.2, F1 + 0.006), (0.5, 0.08, 0.01), R.M['yellow'], 0.0))
        R.keep(box(f"lane_{i}", (-21.4 + i * 1.1, -1.2, F1 + 0.006), (0.5, 0.08, 0.01), R.M['yellow'], 0.0))
    label("hold", "Cargo hold", "done", -17.5, 0.0, F1 + 0.1)
    label("catwalk", "Catwalk", "done", -17.0, YW - 1.0, F2 + 0.1)
    return ports

# ------------------------------------------------------------------ flight deck (look_pc.build_fd contents, in the round 14 nose)
def buttons(name, c, w, h, axis, rows, cols, face=1):
    import random
    pal = [R.M['led'], R.M['scrA'], R.M['ledR'], R.M['ledW'], R.M['dark'], R.M['dark'], R.M['yellow'], R.M['scrT']]
    for i in range(rows):
        for j in range(cols):
            u = (j + 0.5) / cols - 0.5; v = (i + 0.5) / rows - 0.5; m = random.choice(pal); k = 0.045
            if axis == 'x': p = (c[0] + face * 0.02, c[1] + u * w, c[2] + v * h); sz = (0.03, k, k)
            elif axis == 'y': p = (c[0] + u * w, c[1] + face * 0.02, c[2] + v * h); sz = (k, 0.03, k)
            else: p = (c[0] + u * w, c[1] + v * h, c[2] + 0.02); sz = (k, k, 0.03)
            R.keep(box(f"{name}_{i}_{j}", p, sz, m, 0.0))

def fd_contents():
    M = R.M; keep = R.keep; rot = R.rot; cyl = R.cyl; pipe = R.pipe; x0, x1 = FD
    dk, w = R.deck("fddeck", x0, x1 - 0.4, F2, 0.28); keep(dk)
    R.grate_strip("aisle", x0 + 0.4, 23.2, -0.6, 0.6, F2 + 0.005, 0.4)
    lined_wall_x("fdaft", x0, -inner_y(x0, F2 + 1, 0.3), inner_y(x0, F2 + 1, 0.3), CEIL, door=(0.0, 1.2))
    # front console under the windscreen
    keep(box("dash", (26.9, 0, F2 + 0.5), (1.0, 3.0, 1.0), M['dark'], 0.06))
    rot(keep(box("dashtop", (26.55, 0, F2 + 1.05), (0.9, 2.9, 0.12), M['rib'], 0.03)), 'y', math.radians(-14))
    for i, y in enumerate((-1.05, -0.35, 0.35, 1.05)):
        s_ = box(f"mfd{i}", (26.15, y, F2 + 1.22), (0.04, 0.6, 0.4), M['scrT'] if i % 3 else M['scrA'], 0.0); keep(s_); rot(s_, 'y', math.radians(-20))
    for i, y in enumerate((-1.3, 0.0, 1.3)):
        buttons(f"dashb{i}", (26.6, y, F2 + 1.08), 0.28 if i != 1 else 0.34, 0.4, 'z', 5, 3)
    # pilot + co-pilot seats with stick consoles
    for s in (-1, 1):
        y = s * 0.95
        keep(box(f"seatbase{s}", (25.2, y, F2 + 0.22), (0.55, 0.45, 0.44), M['rib'], 0.04))
        keep(box(f"seat{s}", (25.2, y, F2 + 0.55), (0.62, 0.6, 0.16), M['seat'], 0.05))
        b = box(f"seatback{s}", (24.82, y, F2 + 1.05), (0.16, 0.6, 0.95), M['seat'], 0.05); keep(b); rot(b, 'y', math.radians(-12))
        keep(box(f"head{s}", (24.7, y, F2 + 1.62), (0.14, 0.34, 0.3), M['seat'], 0.05))
        for a in (-1, 1): keep(box(f"arm{s}{a}", (25.25, y + a * 0.36, F2 + 0.78), (0.5, 0.08, 0.06), M['rubber'], 0.02))
        keep(box(f"stickpod{s}", (25.7, y + s * 0.45, F2 + 0.6), (0.4, 0.2, 0.5), M['dark'], 0.03))
        cyl(f"stick{s}", (25.75, y + s * 0.45, F2 + 1.0), 0.03, 0.3, M['rubber'])
        rot(keep(box(f"harness{s}", (24.92, y, F2 + 1.05), (0.03, 0.08, 0.9), M['strap'], 0.0)), 'y', math.radians(-12))
    keep(box("pedestal", (25.75, 0, F2 + 0.45), (1.0, 0.45, 0.9), M['dark'], 0.05))
    buttons("pedb", (25.6, 0, F2 + 0.9), 0.55, 0.34, 'z', 4, 6)
    for k in (-1, 1):
        rot(keep(box(f"throttle{k}", (26.0, k * 0.1, F2 + 1.05), (0.05, 0.05, 0.3), M['rubber'], 0.01)), 'y', math.radians(20))
        keep(box(f"thrknob{k}", (26.05, k * 0.1, F2 + 1.2), (0.09, 0.07, 0.06), M['yellow'] if k > 0 else M['red'], 0.01))
    # captain's command chair on a low dais behind the pilots (captain, not operator), crew board on an arm
    keep(box("dais", (22.4, 0, F2 + 0.2), (1.6, 1.8, 0.4), M['rib'], 0.06))
    keep(box("dais_hz", (23.21, 0, F2 + 0.38), (0.04, 1.8, 0.05), M['yellow'], 0.0))
    zc = F2 + 0.4
    cyl("cappost", (22.4, 0, zc + 0.2), 0.12, 0.4, M['rib'])
    keep(box("capseat", (22.4, 0, zc + 0.5), (0.7, 0.7, 0.18), M['seat'], 0.06))
    b = box("capback", (22.0, 0, zc + 1.05), (0.18, 0.72, 1.05), M['seat'], 0.06); keep(b); rot(b, 'y', math.radians(-10))
    for a in (-1, 1):
        keep(box(f"caparm{a}", (22.45, a * 0.42, zc + 0.78), (0.6, 0.12, 0.1), M['rubber'], 0.03))
        buttons(f"capab{a}", (22.55, a * 0.42, zc + 0.83), 0.35, 0.08, 'z', 1, 4)
    beam("boardarm", (22.6, 0.55, zc + 0.8), (22.95, 0.62, zc + 1.15), 0.06, 0.06, M['rib'])
    b = box("crewboard", (23.0, 0.45, zc + 1.25), (0.05, 0.55, 0.38), M['scrT'], 0.0); keep(b); rot(b, 'z', math.radians(-25))
    # systems desk on the far side, lockers + fire station by the hatch, room panel
    yS = inner_y(21.4, F2 + 0.9, 0.3)
    keep(box("sysdesk", (21.4, yS - 0.45, F2 + 0.45), (1.5, 0.8, 0.9), M['dark'], 0.05))
    for i in range(3): keep(box(f"sysscr{i}", (20.9 + i * 0.5, yS - 0.12, F2 + 1.4), (0.42, 0.05, 0.36), M['scrT'] if i != 1 else M['scrA'], 0.0))
    buttons("sysb", (21.4, yS - 0.5, F2 + 0.9), 1.2, 0.5, 'z', 3, 10)
    keep(box("syschair", (21.4, yS - 1.25, F2 + 0.5), (0.5, 0.5, 0.12), M['seat'], 0.04))
    keep(box("syschairback", (21.4, yS - 1.5, F2 + 0.85), (0.5, 0.1, 0.6), M['seat'], 0.04))
    cyl("syschairpost", (21.4, yS - 1.25, F2 + 0.22), 0.05, 0.44, M['rib'])
    yL = inner_y(19.7, F2 + 1.0, 0.3)
    for i in range(2):
        keep(box(f"fdlocker{i}", (19.55 + i * 0.62, yL - 0.3, F2 + 1.0), (0.58, 0.5, 2.0), M['olive'], 0.03))
        keep(box(f"fdlockerv{i}", (19.55 + i * 0.62, yL - 0.56, F2 + 1.75), (0.3, 0.02, 0.1), M['dark'], 0.0))
    R.fire_station("fireFD", (20.75, yL - 0.08, F2 + 1.3))
    R.room_panel("fdpanel", (x0 + 0.3, 1.2, F2 + 1.4), (1, 0))
    # overhead runs along the far upper wall, wall lamps
    for i, (c, r) in enumerate(((M['pipeB'], 0.07), (M['pipeR'], 0.05), (M['pipeS'], 0.05))):
        pipe(f"ovh{i}", [(x0 + 0.3, inner_y(x0 + 0.3, 7.3) - 0.25 - i * 0.16, 7.35 - i * 0.12), (23.4, inner_y(23.4, 7.3) - 0.25 - i * 0.16, 7.35 - i * 0.12)], r, c, 8)
    # loose life: mug on the dash, headset on a seat back, helmet on the systems desk, bag strapped by the lockers, med kit
    cyl("mug", (26.6, -1.0, F2 + 1.16), 0.045, 0.1, M['white'])
    cyl("headset", (24.75, 0.95, F2 + 1.72), 0.12, 0.05, M['rubber'], 'X')
    bpy.ops.mesh.primitive_uv_sphere_add(radius=0.17, location=(21.0, yS - 0.5, F2 + 1.08), segments=14, ring_count=8)
    h = bpy.context.object; h.data.materials.append(M['white']); keep(h)
    keep(box("bag", (20.3, yL - 0.9, F2 + 0.25), (0.6, 0.35, 0.5), M['olive'], 0.08))
    keep(box("medkit", (19.22, 2.0, F2 + 1.4), (0.08, 0.45, 0.32), M['white'], 0.02))
    keep(box("medx1", (19.27, 2.0, F2 + 1.4), (0.02, 0.22, 0.06), M['red'], 0.0)); keep(box("medx2", (19.27, 2.0, F2 + 1.4), (0.02, 0.06, 0.22), M['red'], 0.0))
    # cockpit glass seen from inside (round 14 'point' panes, drawn on the inner face of the hull)
    before = set(bpy.data.objects)
    a2.nose_panes(a2.NOSE_VARIANTS[a2.NOSE], a2.NOSE_PANES[a2.NOSE], P, off=-0.27, fw=0.06)
    panes = [o for o in bpy.data.objects if o not in before]
    for o in panes:
        slope_bisect(o)
        bm = bmesh.new(); bm.from_mesh(o.data); mw = o.matrix_world
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if gone(mw @ f.calc_center_median())], context='FACES'); bm.to_mesh(o.data); bm.free()
        keep(o)
    label("fd", "Flight deck", "done", 24.2, 0.0, F2 + 0.1)

# ------------------------------------------------------------------ build
def build():
    for o in list(bpy.data.objects):
        if o.name not in KEEP: bpy.data.objects.remove(o, do_unlink=True)
    objs = a2.body(P)
    bpy.context.view_layer.update(); dg = bpy.context.evaluated_depsgraph_get()
    for o in objs:
        if o.type == 'MESH' and o.modifiers:
            me = bpy.data.meshes.new_from_object(o.evaluated_get(dg)); o.modifiers.clear(); o.data = me
    # round 13 engine art on the pods (as cutaway.py 'art')
    art.CUTMAT = None; art.ATTACH.clear(); art.HOST.clear()
    PA = dict(P); PA.update(ARTM); PA['paint'] = bpy.data.materials["paint"]; PA['olive'] = bpy.data.materials["olive"]
    PA['gun'] = bpy.data.materials["gun"]; PA['fan'] = bpy.data.materials["fanmetal"]
    names = [o.name for o in objs]; before = {o.name for o in bpy.data.objects}
    for s in (-1, 1):
        art.engine_art(PA, "A_fpod", s, a2.FPOD); art.engine_art(PA, "A_rpod", s, a2.RPOD)
    art.place_all()
    objs = [bpy.data.objects[n] for n in names if n in bpy.data.objects] + [o for o in bpy.data.objects if o.name not in before and o.type in ('MESH', 'LIGHT')]
    for o in list(objs):
        if o.name.endswith("_cut") or o.name in ("A_hull", "A_nose", "A_sterndoor") or \
           o.name.startswith(("A_fpod-1", "A_rpod-1", "A_fcheek-1", "A_rcheek-1", "A_fstrut-1", "A_rstrut-1", "A_fspon-1", "A_rspon-1")):
            objs.remove(o); bpy.data.objects.remove(o, do_unlink=True)
    # hull shell: hollowed loft, stern opening, room spans handed to the rooms' own skin
    hull = hull_loft("C_hull", P['paint'], 0.15); a2.underpaint(hull, P)
    inner = inner_loft("C_inner"); inner.hide_render = True
    sol = hull_loft("C_solid", None, 0.0); sol.hide_render = True
    apply_one(hull, inner)
    stc = a2.stern_cutter(P); stc.name = "cut_stern"; a2.CUTS.remove(stc) if stc in a2.CUTS else None
    apply_one(hull, stc)
    hg = ghost(hull)                                  # closed-ship light blocker (uncut)
    for i, (xa, xb) in enumerate(ROOM_CUTS):
        c = box_cut(f"cut_room{i}", xa, xb, -20, 20, F2 - 0.6, 30); apply_one(hull, c)
    NOSEC[0] = nose_cutter(); apply_one(hull, NOSEC[0])
    # near side bay: hollow the blister (room behind its door), as the old cutaway did
    nb = box_cut("cut_bayroom", -12.9, 0.9, -8.35, -3.6, F2, 8.4); apply_one(hull, nb)
    for o in objs:
        if o.name.startswith("A_bay-1") and o.type == 'MESH' and not is_open(o): apply_one(o, nb)
    dh = prism("cut_dollhouse", [(-60, F2 + WAIST), (YCUT, F2 + WAIST), (YCUT, TOPZ), (60, TOPZ), (60, 80), (-60, 80)], -80, 80)
    if not apply_one(hull, dh):
        dh2 = prism("cut_dollhouse2", [(-60, F2 + WAIST + 0.023), (YCUT + 0.017, F2 + WAIST + 0.023), (YCUT + 0.017, TOPZ + 0.011), (60, TOPZ + 0.011), (60, 80), (-60, 80)], -80, 80)
        apply_one(hull, dh2)
    clip, free = structure()
    for o in clip: apply_one(o, sol, 'INTERSECT')
    for o in list(objs) + clip + free:
        if o.name in bpy.data.objects and o.type == 'MESH' and not o.hide_render: dollhouse_obj(o, dh)
    for o in [o for o in bpy.data.objects if o.name.startswith(("cut_", "C_solid", "C_inner"))]: bpy.data.objects.remove(o, do_unlink=True)
    # far-side bays open on top (plane cut)
    for nm, z in (("A_fspon1", 6.5), ("A_fuelbay1", 4.4), ("A_rstrut1", 8.6)):
        o = bpy.data.objects.get(nm)
        if o is None: continue
        bm = bmesh.new(); bm.from_mesh(o.data)
        bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, z), plane_no=(0, 0, 1), clear_outer=True)
        bm.to_mesh(o.data); bm.free()
    # ---- rooms (they cut themselves the same way: roof at TOPZ, near side at the waist)
    R.build_galley()
    for nm in ("skin", "ribs"):
        o = bpy.data.objects.get(nm)
        if o: o.name = "galley_" + nm
    label("galley", "Galley + mess", "done", -7.0, 1.6, F2 + 0.1)
    R.build_medbay()
    for nm in ("skin", "ribs"):
        o = bpy.data.objects.get(nm)
        if o: o.name = "medbay_" + nm
    label("med", "Med bay", "done", 2.4, 1.8, F2 + 0.1)
    R.RX0, R.RX1 = GALLEY; R.RIBS = [-11.25, -9.75, -8.25, -6.75, -5.25, -3.75, -2.6]
    # corridor along the near side (the approved rooms bring their own stretch)
    corridor(CABIN[0], CABIN[1], gaps=((0.0, 1.0),))
    corridor(CREW[0] + 0.15, CREW[1], gaps=((6.5, 1.0),))
    corridor(LIFTR[0], LIFTR[1] - 0.15, gaps=((14.0, 1.2),))
    label("corr", "Upper corridor", "todo", 9.0, -2.85, F2 + 0.1)
    lined_wall_x("wcrew", CREW[1], YN, inner_y(CREW[1], F2 + 1, 0.32), CEIL, door=(0.6, 1.0))
    lined_wall_x("wlift", LIFTR[1] - 0.15, YN, inner_y(LIFTR[1], F2 + 1, 0.32), CEIL)
    placeholders()
    ports = hold_contents()
    fd_contents()
    # people for scale (real captain bodies): captain in the galley, crew at the table, medic, pilot, loadmaster at the ramp
    R.load_person("man", -9.0, 4.95, 180)
    R.load_person("woman", -4.75, 0.9, -90)
    R.load_person("woman", 2.8, 4.6, -150)
    R.load_person("woman", 21.0, -0.9, 20)
    for o in R.load_person("man", -19.5, -1.6, 30):
        if o.parent is None: o.location.z += F1 - F2
    label("ramp", "Ramp", "done", -26.0, 0.0, 0.6)
    return ports

ports_hold = build()

# ---- lift everything to the landed, kneeling height (pre-lift z -> world z), then legs, doors and ramp in world space
Mk = a2.kneel_matrix(1.0) @ Matrix.Translation((0, 0, a2.LIFT))
bpy.context.view_layer.update()
for o in list(bpy.data.objects):
    if o.name in KEEP or o.parent is not None: continue
    o.matrix_world = Mk @ o.matrix_world
Mw = a2.kneel_matrix(1.0)
a2.bay_doors(P, 1.0, a2.LIFT, Mw); a2.legs(P, 0.0, 0.0, 0.0, Mw); a2.ramp(P, 0.0, 0.0, Mw)
for o in list(bpy.data.objects):   # near-side legs and bay doors go with the near pods; the stowed upper stern door
    if o.type == 'MESH' and o.name.startswith("RAMP_door"): bpy.data.objects.remove(o, do_unlink=True); continue
    if o.type == 'MESH' and o.name.startswith(("LEG_", "A_fbay-1_door", "A_rbay-1_door")):
        lo, hi = wbox(o)
        if (lo.y + hi.y) / 2 < -2.0: bpy.data.objects.remove(o, do_unlink=True)

# ------------------------------------------------------------------ light
import art_look
art_look.apply_livery("trader")                # the parked picture's livery (Halden Haulage)
paint_look.apply(sc, sun, coll, RW)            # materials painted, outside sun + sky like the parked picture, thin lines
bg = world.node_tree.nodes["Background"]
W = lambda x, y, z: Vector((x, y, z + DZ))
def area(name, p, size, e, col=(1.0, 0.90, 0.78), rot=None, shape='RECTANGLE'):
    l = bpy.data.lights.new(name, 'AREA'); l.shape = shape
    if shape == 'RECTANGLE': l.size, l.size_y = size
    else: l.size = size[0]
    l.energy = e; l.color = col; o = bpy.data.objects.new(name, l); sc.collection.objects.link(o); o.location = W(*p)
    if rot: o.rotation_euler = rot
    return o
def spot(name, p, aim, e, col=(1.0, 0.90, 0.78), size=110, blend=0.6, soft=0.06):
    l = bpy.data.lights.new(name, 'SPOT'); l.energy = e; l.color = col; l.spot_size = math.radians(size); l.spot_blend = blend; l.shadow_soft_size = soft
    o = bpy.data.objects.new(name, l); sc.collection.objects.link(o); o.location = W(*p)
    o.rotation_euler = (Vector(aim) - Vector(p)).to_track_quat('-Z', 'Y').to_euler(); return o
CEILZ = F2 + CEIL - 0.05
# galley + med bay: their approved day rigs (hidden ceiling panels, near-bay panels, key spots)
for x in (-10.0, -7.0, -4.0, 1.7, 3.1): area(f"hid{x}", (x, 1.6, CEILZ), (0.5, 0.2), 95)
for x in (-10.5, -7.0, -3.5, 1.0, 3.6):
    for y in (-2.9, -5.3): area(f"nb{x}{y}", (x, y, F2 + CEIL - 0.1), (1.2, 0.3), 24)
for nm, p, aim, e in (("key", (-11.2, -1.6), (-6.5, 2.6), 900), ("key2", (-4.8, -1.8), (-3.0, 3.5), 450),
                      ("mkey", (1.2, -1.6), (2.8, 3.6), 520), ("mkey2", (3.6, -1.8), (3.6, 4.2), 260)):
    spot(nm, (p[0], p[1], CEILZ), (aim[0], aim[1], F2), e)
# placeholder rooms + corridor: plain hidden ceiling panels
for x in (-0.6, 5.5, 8.2, 10.9, 13.6, 17.8): area(f"hidp{x}", (x, 1.8, CEILZ), (0.8, 0.3), 110)
for x in range(-1, 19, 3): area(f"hidc{x}", (x + 0.5, -2.85, CEILZ), (1.0, 0.25), 30)
for x in range(2, 19, 3): area(f"void{x}", (x + 0.5, -5.2, CEILZ), (1.2, 0.3), 45)
area("baylight", (-6.0, -5.6, CEILZ), (3.0, 0.4), 90)
# daylight through the portholes (galley, med bay, hold): a tight cool spot just inside each glass + soft sky fill
dsun = Vector((-0.53, 0.6, 0.6)).normalized()
for i, pc in enumerate(list(R.PORTS) + ports_hold):
    pc = Vector(pc)
    spot(f"port{i}", tuple(pc - Vector((0, 0.25, 0))), tuple(pc - dsun * 3.0 - Vector((0, 0.25, 0))), 500, (1.0, 0.96, 0.88), 20, 0.3, 0.03)
    area(f"portfill{i}", tuple(pc + Vector((0, -0.12, 0))), (0.5,), 50, (0.8, 0.88, 1.0), (math.radians(-90), 0, 0), 'DISK')
# hold: hidden ceiling + near-wall lamps, soft fill (daylight also comes in by the open ramp)
for i, x in enumerate((-21.0, -17.5, -14.0)):
    area(f"hh{i}", (x, 0.0, TOPZ - 0.1), (1.4, 0.3), 260, (1.0, 0.8, 0.56))
    area(f"hn{i}", (x, -6.0, F1 + 2.6), (1.4, 0.3), 90, (1.0, 0.8, 0.56), (math.radians(55), 0, 0))
area("holdfill", (-17.0, 1.0, TOPZ - 0.2), (9, 6), 180, (1.0, 0.82, 0.62))
area("fwdhold", (-9.0, 0.0, F2 - 0.7), (3.0, 0.5), 60, (1.0, 0.8, 0.56))
# flight deck: hidden ceiling panels + cut-away near consoles, cool daylight from the glass on the far side, screen spill
for i, (p, sz, col, e, side) in enumerate([((20.4, 0.0, CEILZ), (1.8, 0.6), (1.0, 0.8, 0.58), 50, 0), ((22.4, 0.0, CEILZ), (1.8, 0.6), (1.0, 0.8, 0.58), 50, 0),
                                           ((24.6, 0.3, F2 + 2.0), (1.6, 0.6), (1.0, 0.8, 0.58), 36, 0),
                                           ((21.0, -3.3, F2 + 1.7), (1.4, 0.6), (0.55, 0.8, 0.82), 28, 1), ((23.2, -3.0, F2 + 1.6), (1.4, 0.6), (1.0, 0.68, 0.38), 24, 1)]):
    area(f"hidfd{i}", p, sz, e, col, (math.radians(70), 0, 0) if side else None)
for i, x in enumerate((23.2, 25.0, 26.6)):
    y = inner_y(x, F2 + 1.0, 0.3) - 0.15
    area(f"fdsky{i}", (x, y, F2 + 1.1), (1.2, 0.5), 70, (0.8, 0.88, 1.0), (math.radians(-90), 0, 0))
for nm, p, col, e in (("spillD", (26.2, 0, F2 + 1.6), (0.5, 0.85, 0.9), 14), ("spillC", (21.4, 2.2, F2 + 1.7), (0.45, 0.6, 1.0), 9)):
    l = bpy.data.lights.new(nm, 'POINT'); l.color = col; l.energy = e; l.shadow_soft_size = 0.4
    o = bpy.data.objects.new(nm, l); sc.collection.objects.link(o); o.location = W(*p)
for m in bpy.data.materials:            # kit lamp lenses
    if m.name.startswith("lamp") and m.node_tree and "BSDF" in m.node_tree.nodes:
        m.node_tree.nodes["BSDF"].inputs["Emission Strength"].default_value = 6
sc.cycles.max_bounces = 4

# ------------------------------------------------------------------ shoot: the parked picture's camera, painted + thin lines
RH = round(RW * 1130 / 1600)
tgt = Vector((-1.5, 0, 5.0))
cam.location = tgt + GC * 200; cd.ortho_scale = 78.0; cam.rotation_euler = (-GC).to_track_quat('-Z', 'Y').to_euler()
sc.render.resolution_x, sc.render.resolution_y = RW, RH; sc.render.resolution_percentage = 100
sc.render.line_thickness = 0.45 + 0.30 * RW / 1000
sc.render.film_transparent = True
for g in [o for o in coll.objects if o.type == 'MESH' and o.name.startswith(("sand", "pad", "gnd", "ground"))]: g.hide_render = True
for o in bpy.data.objects:   # the pad/ground from paint_look stays out (the page draws its own ground + shadow)
    if o.name.startswith(("sand", "pad", "Sand", "Pad")): o.hide_render = True
st = sc.render.image_settings
try: st.media_type = 'IMAGE'
except Exception: pass
st.file_format = 'OPEN_EXR'; st.color_mode = 'RGBA'; st.color_depth = '16'
base = os.path.join(OUT, f"ship_cut_{LEVEL}")
# labels: where each room name sits in the picture
info = {"w": RW, "h": RH, "ortho": 78.0, "target": [-1.5, 0, 5.0], "cam_dir": [round(c, 4) for c in GC], "m_per_px": 78.0 / RW,
        "rooms": [{"key": k, "name": n, "status": s, "px": [round(v.x * RW, 1), round((1 - v.y) * RH, 1)]}
                  for k, n, s, p in LABELS for v in [world_to_camera_view(sc, cam, W(*p))]]}
json.dump(info, open(base + ".json", "w"), indent=1)
if "blend" in ARGS: bpy.ops.wm.save_as_mainfile(filepath=base + ".blend")
HOLD = bpy.data.materials.new("holdout_all"); HOLD.use_nodes = True
_hn = HOLD.node_tree; [_hn.nodes.remove(n) for n in list(_hn.nodes) if n.type == 'BSDF_PRINCIPLED']
_hn.links.new(_hn.nodes.new("ShaderNodeHoldout").outputs[0], _hn.nodes["Material Output"].inputs[0])
exr, lexr = base + ".exr", base + "_ln.exr"
sc.render.use_freestyle = False; sc.render.filepath = exr; bpy.ops.render.render(write_still=True)
print("shaded pass done", flush=True)
vl = sc.view_layers[0]; sc.cycles.samples, sc.cycles.use_denoising = 1, False
vl.material_override = HOLD; sc.render.use_freestyle = True; sc.render.filepath = lexr
bpy.ops.render.render(write_still=True)
print("line pass done", flush=True)

def _load(p):
    import numpy as np
    im = bpy.data.images.load(p); w, h = im.size
    a = np.empty(w * h * 4, np.float32); im.pixels.foreach_get(a); bpy.data.images.remove(im)
    return a.reshape(h, w, 4)[::-1]
import numpy as np
c = _load(exr); a = np.clip(c[..., 3:4], 0, 1)
rgb = paint_look._srgb(c[..., :3] / np.maximum(a, 1e-4)).astype(np.float32)
rgb = paint_look.kuwahara(rgb, 2 if not FAST else 1).astype(np.float32)
lum = (rgb @ np.array([0.299, 0.587, 0.114], np.float32))[..., None]
rgb = np.clip(lum + (rgb - lum) * 1.12, 0, 1); rgb = np.clip(0.5 + (rgb - 0.5) * 1.08, 0, 1)
l = _load(lexr); fa = np.clip(l[..., 3:4], 0, 1); frgb = paint_look._srgb(l[..., :3] / np.maximum(fa, 1e-4))
den = np.maximum(a + fa * (1 - a), 1e-4)
rgb = rgb * (1 - fa) * a / den + frgb * fa / den; a = a + fa * (1 - a)
h, w_, _ = rgb.shape
out = np.concatenate([rgb, a], -1)[::-1].astype(np.float32).ravel()
im = bpy.data.images.new("out", w_, h, alpha=True); im.pixels.foreach_set(out)
im.filepath_raw = base + ".png"; im.file_format = 'PNG'; im.save()
os.remove(exr); os.remove(lexr)
print("wrote", base + ".png", flush=True)
