# Brask A Strider: dollhouse cutaway at the fixed landing heading (greybox).
# python cutaway.py [fast] [only=out,low,up]
# Camera = game corner view, 35 deg down, from the stern-starboard... (-x,-y) corner: ramp lower-left, nose upper-right.
import sys, os, json, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
if os.path.isdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), "pylib")): sys.path.append(os.path.join(os.path.dirname(os.path.abspath(__file__)), "pylib"))
if "--" in sys.argv: sys.argv = [sys.argv[0]] + sys.argv[sys.argv.index("--") + 1:]
import bpy, bmesh
from mathutils import Vector, Matrix
from bpy_extras.object_utils import world_to_camera_view
import kit, a2
from kit import loft, prof, box, beam, slab, _obj, mat

FAST = "fast" in sys.argv
ART = "art" in sys.argv          # round 14: round 13 engines on the pods, factory livery, painted + thin lines (two passes)
ONLY = next((a[5:].split(",") for a in sys.argv if a.startswith("only=")), ["out", "low", "up", "sec"])
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "out14_cut" if "art" in sys.argv else "out3"); os.makedirs(OUT, exist_ok=True)
bpy.ops.wm.read_homefile(use_empty=True)
sc = bpy.context.scene
bpy.ops.mesh.primitive_plane_add(size=400, location=(0, 0, 0))
g = bpy.context.object; g.is_shadow_catcher = True; g.name = "ground"; g.data.materials.append(kit.mat("gnd", (1, 1, 1)))
coll = bpy.data.collections.new("noink"); sc.collection.children.link(coll); sc.collection.objects.unlink(g); coll.objects.link(g)
sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.cycles.samples = 6 if FAST else 24; sc.cycles.use_denoising = True
if "gpu" in sys.argv:   # PC: RTX via OptiX
    try:
        pr = bpy.context.preferences.addons["cycles"].preferences; pr.compute_device_type = 'OPTIX'; pr.get_devices()
        for d in pr.devices: d.use = (d.type == 'OPTIX')
        sc.cycles.device = 'GPU'
    except Exception as e: print("GPU setup failed", e, flush=True)
sc.cycles.max_bounces = 3; sc.render.film_transparent = True; sc.view_settings.view_transform = 'Standard'
sc.render.use_freestyle = True; sc.render.line_thickness_mode = 'ABSOLUTE'
fs = sc.view_layers[0].freestyle_settings; fs.crease_angle = math.radians(150)
ls = fs.linesets[0] if fs.linesets else fs.linesets.new("ink")
if ls.linestyle is None: ls.linestyle = bpy.data.linestyles.new("ink")
ls.linestyle.color = (0.1, 0.1, 0.11); ls.linestyle.thickness = 1.5
ls.select_by_visibility = True; ls.select_by_edge_types = True; ls.select_silhouette = ls.select_border = ls.select_crease = True
ls.select_by_collection = True; ls.collection = coll; ls.collection_negation = 'EXCLUSIVE'
world = bpy.data.worlds.new("w"); sc.world = world; world.use_nodes = True
bg = world.node_tree.nodes["Background"]; bg.inputs[0].default_value = (0.93, 0.92, 0.9, 1); bg.inputs[1].default_value = 1.1
sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", 'SUN')); sc.collection.objects.link(sun)
sun.data.energy = 3.0; sun.data.angle = math.radians(6)
# light from the camera's side and high, so the open rooms are lit (not shadowed by the far walls)
sun.rotation_euler = (-Vector((-0.28, -0.42, 0.86)).normalized()).to_track_quat('-Z', 'Y').to_euler()
cd = bpy.data.cameras.new("cam"); cd.type = 'ORTHO'; cd.clip_end = 400
cam = bpy.data.objects.new("cam", cd); sc.collection.objects.link(cam); sc.camera = cam
KEEP = {"ground", "sun", "cam"}
kit.MATS.clear(); P = kit.palette()
P.update(floor=mat("floor", (0.48, 0.47, 0.45)), wall=mat("wall", (0.86, 0.85, 0.82)), sect=mat("sect", (0.20, 0.17, 0.15)),
         furn=mat("furn", (0.36, 0.37, 0.39)), soft=mat("soft", (0.55, 0.47, 0.38)), crate=mat("crate", (0.62, 0.52, 0.36)),
         grate=mat("grate", (0.5, 0.5, 0.5)))
GC = Vector((-math.cos(math.radians(35)) * math.cos(math.radians(45)), -math.cos(math.radians(35)) * math.sin(math.radians(45)), math.sin(math.radians(35))))
DZ = a2.LIFT - a2.KNEEL_F   # pre-lift z -> world z when landed + kneeling (level kneel)

F1, F2 = 2.4, 5.4          # deck floor tops (pre-lift): main deck, upper deck
C1, C2 = 5.1, 8.4          # ceilings
WAIST = 1.2                # cut-wall height above the floor on the near side
YCUT = 2.0                 # walls with y < YCUT are cut to waist height; far walls (y > YCUT) stay full height

HULL = a2.ALL_SECS

def rings3():
    """3D hull + nose rings for the picked nose (front ring is raked), with a planar slice at x 27.6 for the inner shell."""
    R = [[(x, y, z) for y, z in r] for x, r in a2.HULL_SECS[:-1]] + [list(r) for r in a2.NOSE_VARIANTS[a2.NOSE]]
    a, b = R[-2], R[-1]; xs = 27.6
    sl = []
    for pa, pb in zip(a, b):
        t = (xs - pa[0]) / (pb[0] - pa[0]); sl.append((xs, pa[1] + (pb[1] - pa[1]) * t, pa[2] + (pb[2] - pa[2]) * t))
    return R[:-1] + [sl, b]

def hull_loft(name, m, bevel):
    if a2.NOSE == "r10": return loft(name, HULL, m, bevel)
    return a2.loft3(name, rings3(), m, bevel)

def inner_loft(name, m):
    if a2.NOSE == "r10":
        return loft(name, [(max(x, a2.TAIL_X + 0.25), offset_ring(r, 0.25)) for x, r in HULL if x < 28.0], m, 0.0)
    out = []
    for r in rings3():
        x = r[0][0]
        if any(abs(p[0] - x) > 1e-6 for p in r) or x >= 28.0: continue
        out.append([(max(x, a2.TAIL_X + 0.25), y, z) for y, z in offset_ring([(p[1], p[2]) for p in r], 0.25)])
    return a2.loft3(name, out, m, 0.0)

def offset_ring(pts, t):
    """move a closed convex (y, z) ring inward by t (mitred)."""
    n = len(pts); P_ = [Vector(p) for p in pts]
    area = sum(P_[i].x * P_[(i + 1) % n].y - P_[(i + 1) % n].x * P_[i].y for i in range(n))
    sgn = 1 if area > 0 else -1   # ccw -> inward normal is the left normal
    def nrm(a, b):
        d = (b - a).normalized(); return Vector((-d.y, d.x)) * sgn
    out = []
    for i in range(n):
        a, b, c = P_[i - 1], P_[i], P_[(i + 1) % n]
        n1, n2 = nrm(a, b), nrm(b, c); m = (n1 + n2)
        m = m.normalized() * (t / max(0.35, m.normalized().dot(n1)))
        out.append(tuple(b + m))
    return out

def is_open(o):
    bm = bmesh.new(); bm.from_mesh(o.data)
    r = any(not e.is_manifold for e in bm.edges); bm.free(); return r

def cut_open(o, pred):
    """open surfaces (window band grids) can't take a boolean: drop the faces past the cut instead."""
    bm = bmesh.new(); bm.from_mesh(o.data); mw = o.matrix_world
    dead = [f for f in bm.faces if pred(mw @ f.calc_center_median())]
    bmesh.ops.delete(bm, geom=dead, context='FACES'); bm.to_mesh(o.data); bm.free()

def clear():
    for o in list(bpy.data.objects):
        if o.name not in KEEP: bpy.data.objects.remove(o, do_unlink=True)
    for m in list(bpy.data.meshes):
        if m.users == 0: bpy.data.meshes.remove(m)

def prism(name, poly_yz, x0, x1, m=None):
    """closed prism: polygon in the y-z plane extruded along x."""
    bm = bmesh.new()
    a = [bm.verts.new((x0, y, z)) for y, z in poly_yz]; b = [bm.verts.new((x1, y, z)) for y, z in poly_yz]
    n = len(a)
    for i in range(n):
        j = (i + 1) % n; bm.faces.new((a[i], a[j], b[j], b[i]))
    bm.faces.new(list(reversed(a))); bm.faces.new(b)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    o = _obj(name, bm, m, 0.0); o.hide_render = True; o.display_type = 'WIRE'
    return o

def boolean(o, cutter, op='DIFFERENCE'):
    md = o.modifiers.new(cutter.name, 'BOOLEAN'); md.operation = op; md.solver = 'EXACT'; md.object = cutter
    try: md.material_mode = 'TRANSFER'
    except Exception: pass

FALLBACK = [None]   # callable(o) used when a boolean blows up (non-manifold input)

def seq_apply(o, cutters):
    """apply booleans one at a time; a cutter that blows the mesh up is skipped (reported), the rest still apply."""
    ok = True
    for c in cutters:
        boolean(o, c)
        bpy.context.view_layer.update(); dg = bpy.context.evaluated_depsgraph_get()
        me = bpy.data.meshes.new_from_object(o.evaluated_get(dg))
        span = max((max(v.co[i] for v in me.vertices) - min(v.co[i] for v in me.vertices)) for i in range(3)) if len(me.vertices) else 999
        o.modifiers.clear()
        if span > 70: print("skip cutter", c.name, "on", o.name, flush=True); ok = False
        else: o.data = me
    return ok

def bake(objs):
    bpy.context.view_layer.update(); dg = bpy.context.evaluated_depsgraph_get()
    for o in objs:
        if o.type == 'MESH' and o.modifiers:
            me = bpy.data.meshes.new_from_object(o.evaluated_get(dg))
            span = max((max(v.co[i] for v in me.vertices) - min(v.co[i] for v in me.vertices)) for i in range(3)) if len(me.vertices) else 0
            o.modifiers.clear()
            if span > 70 and FALLBACK[0]:
                print("fallback cut:", o.name, flush=True); FALLBACK[0](o)
            else:
                o.data = me

# ------------------------------------------------------------------ interior (pre-lift coords)
LABELS = []   # (deck, key, text, (x, y, z) pre-lift)
def room(deck, key, text, x, y=1.6, z=None):
    LABELS.append((deck, key, text, (x, y, z if z is not None else (F1 if deck == "low" else F2) + 0.1)))

def wall_x(name, x, y0, y1, z0, z1, door=None, dh=2.1):
    """transverse wall at x from y0..y1; door = (yc, width) leaves a 2.1 m opening."""
    parts = []
    if door:
        yc, w = door
        if yc - w / 2 > y0: parts.append(box(name + "a", (x, (y0 + yc - w / 2) / 2, (z0 + z1) / 2), (0.16, yc - w / 2 - y0, z1 - z0), P['wall'], 0.0))
        if yc + w / 2 < y1: parts.append(box(name + "b", (x, (yc + w / 2 + y1) / 2, (z0 + z1) / 2), (0.16, y1 - yc - w / 2, z1 - z0), P['wall'], 0.0))
        if z1 - z0 - dh > 0.05: parts.append(box(name + "h", (x, yc, (z0 + dh + z1) / 2), (0.16, w, z1 - z0 - dh), P['wall'], 0.0))
    else:
        parts.append(box(name, (x, (y0 + y1) / 2, (z0 + z1) / 2), (0.16, y1 - y0, z1 - z0), P['wall'], 0.0))
    return parts

def wall_y(name, y, x0, x1, z0, z1, doors=()):
    """longitudinal wall at y from x0..x1 with door openings (xc, width)."""
    parts, xs = [], [x0]
    for xc, w in sorted(doors): xs += [xc - w / 2, xc + w / 2]
    xs.append(x1)
    for i in range(0, len(xs), 2):
        a, b = xs[i], xs[i + 1]
        if b - a > 0.05: parts.append(box(f"{name}{i}", ((a + b) / 2, y, (z0 + z1) / 2), (b - a, 0.16, z1 - z0), P['wall'], 0.0))
    for xc, w in doors:
        parts.append(box(f"{name}h{xc}", (xc, y, (z0 + 2.1 + z1) / 2), (w, 0.16, z1 - z0 - 2.1), P['wall'], 0.0))
    return parts

def locker_row(name, x0, n, y, z, w=0.9, d=0.6, h=2.1, m='furn', step=None):
    out = []
    for i in range(n):
        x = x0 + i * (step or w + 0.05)
        out.append(box(f"{name}{i}", (x, y, z + h / 2), (w, d, h), P[m], 0.03))
        out.append(box(f"{name}{i}h", (x, y - d / 2 - 0.02, z + 1.1), (0.08, 0.04, 0.4), P['orange'], 0.0))
    return out

def cyl(name, c, r, L, m, axis='Z', n=16):
    rot = {'Z': (0, 0, 0), 'X': (0, math.pi / 2, 0), 'Y': (math.pi / 2, 0, 0)}[axis]
    bpy.ops.mesh.primitive_cylinder_add(radius=r, depth=L, location=c, rotation=rot, vertices=n)
    o = bpy.context.object; o.name = name; o.data.materials.append(m); return o

LIFT_X, LIFT_W = 16.5, 2.2      # lift shaft centre + size (under the docking collar)
CH_TOP = 10.85                  # airlock chamber ceiling (inside the roof housing)
AV_F, NC_F = 3.0, 3.45          # avionics bay floor, nose crawlspace floor

def interior(level):
    clip, free = [], []
    PIPES = []   # clip = intersected with the hull solid, free = placed inside by hand
    # ---------------- floors
    clip.append(box("I_floor1", (-0.8, 0, F1 - 0.15), (42.4, 16, 0.3), P['floor'], 0.0))         # x -22.0 .. 20.4 (ramp hinge)
    clip.append(box("I_floor2", (8.0, 0, F2 - 0.15), (40.0, 16, 0.3), P['floor'], 0.0))         # x -12 .. 28
    clip.append(box("I_floorav", (22.4, 0, AV_F - 0.15), (4.0, 14, 0.3), P['floor'], 0.0))      # avionics, x 20.4 .. 24.4
    clip.append(box("I_floornc", (25.85, 0, NC_F - 0.1), (2.9, 14, 0.2), P['grate'], 0.0))     # crawlspace, x 24.4 .. 27.3
    clip.append(box("I_nosefill", (28.4, 0, 2.52), (2.2, 14, 5.05), P['sect'], 0.0))           # solid nose tip
    free.append(box("I_step", (20.15, 0, F1 + 0.15), (0.5, 1.4, 0.3), P['floor'], 0.0))
    # ---------------- main deck walls
    clip += wall_x("I_bh-4", -4.5, -8, 8, F1, C1, door=(-2.0, 1.6))
    for x in (3.5, 8.5, 13.3): clip += wall_x(f"I_bh{x}", x, -0.9, 8, F1, C1)
    clip += wall_y("I_corr1", -2.4, -4.5, 13.3, F1, C1, doors=((-0.5, 1.6), (6.0, 1.2), (10.9, 1.2)))
    clip += wall_x("I_bh20", 20.4, -8, 8, F1, C1, door=(0.0, 1.2), dh=2.6)
    clip += wall_x("I_bh24", 24.4, -8, 8, AV_F, C1, door=(0.0, 1.0), dh=1.4)
    room("low", "hold", "Cargo hold: 17.5 m floor + 6.9 m ramp, wider and taller than before", -14.0, 0.0)
    room("low", "eng", "Engineering: power plant + coolers", -0.5, 1.2)
    room("low", "life", "Life support: scrubbers, oxygen, water", 6.0, 1.3)
    room("low", "store", "Armoury + stores", 10.9, 1.4)
    room("low", "lift", "Lift room: lift to the ground + suit lockers", 16.5, -2.4)
    room("low", "av", "Avionics + computers (under the flight deck)", 22.4, 0.0)
    room("low", "nose", "Crawlspace to the nose sensors", 26.0, 0.0)
    room("low", "shield", "Shield generators above the front leg well (crawl tube from the bunk room)", 9.6, 8.0, 5.4)
    room("low", "fuel", "Fuel + quantum drive bay (crawl tube from the hold)", -11.6, 7.5, 2.9)
    room("low", "corr", "Main corridor", 4.0, -3.8)
    room("low", "ramp", "Ramp (upper door folded up into the tail)", -27.5, 0.0)
    # hold: crates on pallets, tie-down rails, catwalk along the far side with a ladder
    for i, (x, y, sx, sy, h) in enumerate([(-20.5, 1.2, 2.4, 2.4, 2.4), (-17.6, 1.6, 2.4, 1.6, 1.6), (-17.6, -1.6, 2.4, 1.6, 1.2),
                                           (-14.6, 1.3, 2.0, 2.0, 2.0), (-11.2, 1.4, 2.4, 2.0, 1.8), (-8.3, 1.2, 2.0, 2.0, 1.4),
                                           (-8.3, -1.4, 1.6, 1.4, 0.9), (-5.9, 1.5, 1.6, 1.6, 1.6)]):
        free.append(box(f"I_crate{i}", (x, y, F1 + h / 2), (sx, sy, h), P['crate'], 0.04))
    for y in (-2.6, 2.6):
        free.append(box(f"I_rail{y}", (-14.0, y, F1 + 0.03), (17.0, 0.12, 0.06), P['orange'], 0.0))
        clip.append(box("I_catwalk", (-16.6, 4.9, F2 - 0.1), (10.0, 2.8, 0.2), P['grate'], 0.0))
    free.append(box("I_catrail", (-16.6, 2.15, F2 + 0.5), (10.0, 0.06, 1.0), P['steel'], 0.0))
    for i in range(5):
        free.append(box(f"I_catpost{i}", (-21.4 + i * 2.4, 2.15, F2 + 0.5), (0.08, 0.08, 1.0), P['steel'], 0.0))
    for i in range(7):
        free.append(box(f"I_ladder{i}", (-21.3, 2.9, F1 + 0.35 + i * 0.42), (0.1, 0.6, 0.06), P['steel'], 0.0))
    # engineering: power plant drum with ribs, two coolers, pipes, control desk, overhead cable trays to every bay
    free.append(cyl("I_plant", (-0.5, 1.35, F1 + 1.2), 1.2, 2.4, P['steel'], 'Z', 24))
    for i, z in enumerate((0.35, 1.2, 2.05)):
        free.append(cyl(f"I_plantrib{i}", (-0.5, 1.35, F1 + z), 1.3, 0.14, P['dark'], 'Z', 24))
    free.append(box("I_plantcap", (-0.5, 1.35, F1 + 2.45), (1.5, 1.5, 0.12), P['orange'], 0.0))
    for i, x in enumerate((-3.3, 2.3)):
        free.append(box(f"I_cooler{i}", (x, 2.7, F1 + 1.05), (1.3, 0.9, 2.1), P['furn'], 0.04))
        for k in range(6):
            free.append(box(f"I_cfin{i}{k}", (x - 0.5 + k * 0.2, 2.22, F1 + 1.05), (0.06, 0.08, 1.8), P['steel'], 0.0))
        PIPES.append((f"I_pipe{i}", (x, 3.6, F1 + 1.9), (-0.5, 1.35, F1 + 2.0)))
    free.append(box("I_engdesk", (-3.2, 0.1, F1 + 0.5), (1.2, 0.7, 1.0), P['dark'], 0.03))
    free.append(box("I_engscreen", (-3.2, 0.35, F1 + 1.25), (1.0, 0.08, 0.5), P['glass'], 0.0))
    TRAY = box("I_tray", (5.0, 3.4, C1 - 0.25), (19.0, 0.5, 0.12), P['orange'], 0.0)
    free.append(box("I_breaker", (-4.35, 1.8, F1 + 1.2), (0.12, 1.4, 1.6), P['dark'], 0.02))
    free.append(box("I_enggrate", (-0.5, -0.1, F1 + 0.01), (2.6, 0.9, 0.02), P['grate'], 0.0))
    # life support: scrubber stacks, oxygen bottles, water recycler; crawl tube up to the shield bay in the far shoulder
    for i, x in enumerate((4.2, 5.0, 5.8)):
        free.append(cyl(f"I_scrub{i}", (x, 2.9, F1 + 1.0), 0.35, 2.0, P['cowl'], 'Z', 14))
    for i, z in enumerate((0.4, 1.0)):
        free.append(cyl(f"I_o2{i}", (5.4, 1.6, F1 + z), 0.28, 2.4, P['steel'], 'X', 14))
    free.append(box("I_water", (7.6, 1.4, F1 + 0.6), (1.2, 1.0, 1.2), P['furn'], 0.04))
    # shield generators in the far shoulder arm (room cut in build)
    for i, x in enumerate((8.0, 10.8)):
        free.append(box(f"I_shield{i}", (x, 8.0, 5.05 + 0.5), (1.4, 1.2, 1.0), P['cowl'], 0.08))
        free.append(cyl(f"I_shieldcore{i}", (x, 8.0, 5.05 + 1.2), 0.4, 0.4, P['orange'], 'Z', 12))
    # armoury + stores
    free += locker_row("I_rack", 9.0, 4, 2.95, F1, w=1.0, d=0.7, h=1.9, m='steel')
    free.append(box("I_shelf", (10.9, 0.4, F1 + 0.45), (3.4, 0.7, 0.9), P['crate'], 0.03))
    # fuel tank + quantum drive in the low rear blister (room cut in build), crawl tube from the hold
    free.append(cyl("I_fuel0", (-11.8, 7.75, 3.4), 0.7, 4.2, P['steel'], 'X', 18))
    free.append(box("I_qd", (-8.6, 7.75, 3.3), (1.6, 1.2, 1.3), P['dark'], 0.05))
    free.append(box("I_qdring", (-8.6, 7.75, 3.3), (0.3, 1.4, 1.5), P['orange'], 0.02))
    # avionics bay: computer racks along the far side, sensor desk
    for i, x in enumerate((21.0, 22.0, 23.0)):
        free.append(box(f"I_avrack{i}", (x, 1.9, AV_F + 0.9), (0.8, 0.6, 1.8), P['dark'], 0.03))
        free.append(box(f"I_avled{i}", (x, 1.58, AV_F + 1.3), (0.5, 0.04, 0.1), P['orange'], 0.0))
    free.append(box("I_avdesk", (23.3, -1.5, AV_F + 0.45), (1.2, 0.6, 0.9), P['furn'], 0.03))
    free.append(box("I_sensor", (26.9, 0, NC_F + 0.4), (0.8, 1.2, 0.8), P['steel'], 0.06))
    # ---------------- lift: shaft from the ground (belly) to the airlock in the roof housing
    lz = {"out": F1, "low": F1, "up": F2, "sec": 0.25}[level]
    free.append(box("I_liftpad", (LIFT_X, 0, lz + 0.06), (LIFT_W - 0.2, LIFT_W - 0.2, 0.12), P['orange'], 0.0))
    for x in (LIFT_X - LIFT_W / 2 - 0.05, LIFT_X + LIFT_W / 2 + 0.05):
        for y in (-LIFT_W / 2 - 0.05, LIFT_W / 2 + 0.05):
            free.append(box(f"I_liftpost{x}{y}", (x, y, (lz + CH_TOP) / 2), (0.12, 0.12, CH_TOP - lz), P['steel'], 0.0))
    for z in (F1, F2, 8.45):   # landing frames at each stop
        free.append(box(f"I_liftstop{z}", (LIFT_X, -LIFT_W / 2 - 0.05, z + 0.03), (LIFT_W + 0.2, 0.12, 0.06), P['orange'], 0.0))
    room("sec", "s_ground", "Lift at the ground: steps off under the belly", LIFT_X, 0.0)
    LABELS[-1] = ("sec", "s_ground", LABELS[-1][2], (LIFT_X - 1.4, 0.0, 0.6))
    LABELS.append(("sec", "s_main", "Main deck stop: suit lockers", (LIFT_X - 1.4, 0.0, F1 + 1.2)))
    LABELS.append(("sec", "s_up", "Upper deck stop: emergency suits", (LIFT_X - 1.4, 0.0, F2 + 1.2)))
    LABELS.append(("sec", "s_lock", "Airlock at the top, under the docking collar", (LIFT_X, 0.0, 9.7)))
    LABELS.append(("sec", "s_av", "Avionics bay", (22.4, 0.0, AV_F + 1.0)))
    LABELS.append(("sec", "s_nose", "Crawlspace to the nose sensors", (26.0, 0.0, NC_F + 0.6)))
    LABELS.append(("sec", "s_fd", "Flight deck", (24.0, 0.0, F2 + 1.5)))
    LABELS.append(("sec", "s_eng", "Engineering", (-0.5, 0.0, F1 + 2.6)))
    LABELS.append(("sec", "s_hold", "Cargo hold", (-15.0, 0.0, F1 + 2.6)))
    # suit lockers on the main deck, both sides of the shaft (far wall)
    free += locker_row("I_suitL", 13.85, 2, 1.75, F1, w=0.75, d=0.55, step=0.8)
    free += locker_row("I_suitR", 18.3, 2, 1.65, F1, w=0.75, d=0.55, step=0.8)
    # ---------------- upper deck: galley + side bays, med bay, bunks, captain cabin, lift room, flight deck
    clip += wall_x("I_ubh-12", -12.0, -0.9, 8, F2, C2)
    clip += wall_x("I_ubh-2", -2.0, -0.9, 8, F2, C2)
    clip += wall_x("I_ubh4", 4.0, -0.9, 8, F2, C2)
    clip += wall_x("I_ubh9", 9.0, -0.9, 8, F2, C2)
    clip += wall_x("I_ubh12", 12.2, -8, 8, F2, C2, door=(-2.2, 1.4))
    clip += wall_x("I_ubh19", 19.0, -8, 8, F2, C2, door=(-2.0, 1.2))
    clip += wall_x("I_ubh21", 21.4, -8, 8, F2, C2, door=(0.0, 1.2))
    clip += wall_y("I_corr2", -2.4, -12.0, 12.2, F2, C2, doors=((-7.0, 1.6), (1.0, 1.2), (6.5, 1.2), (10.6, 1.2)))
    room("up", "galley", "Galley + mess", -7.0, 0.6)
    room("up", "bay", "Side bay (lockable door)", -6.0, 7.6)
    room("up", "med", "Med bay + respawn bed", 1.0, 1.4)
    room("up", "bunks", "Crew bunks", 6.5, 1.4)
    room("up", "cabin", "Captain's cabin", 10.6, 1.4)
    room("up", "lift", "Lift room: emergency suits; the lift runs on up to the airlock", 16.5, -2.6)
    room("up", "cockpit", "Flight deck", 25.0, 0.0)
    room("up", "corr", "Upper corridor", 2.0, -3.8)
    room("up", "catwalk", "Catwalk over the hold", -15.0, 4.9)
    room("up", "pylon", "Crawlway through the pylon to the engine (from the catwalk)", -19.6, 7.6, 6.5)
    room("up", "shield2", "Shield bay crawl hatch (bunk room)", 7.5, 6.8, 5.6)
    # galley: table + benches, counters along the far wall
    free.append(box("I_table", (-7.0, 0.8, F2 + 0.72), (3.0, 1.0, 0.08), P['furn'], 0.02))
    for y in (0.0, 1.6):
        free.append(box(f"I_gbench{y}", (-7.0, y, F2 + 0.23), (3.0, 0.45, 0.46), P['soft'], 0.02))
    free.append(box("I_counter", (-10.4, 3.4, F2 + 0.45), (2.6, 0.7, 0.9), P['furn'], 0.02))
    free.append(box("I_counter2", (-7.6, 3.5, F2 + 0.45), (2.6, 0.7, 0.9), P['furn'], 0.02))
    # med bay
    free.append(box("I_medbed", (1.0, 2.6, F2 + 0.4), (2.3, 1.1, 0.8), P['cowl'], 0.12))
    free.append(box("I_medhood", (1.0, 2.9, F2 + 1.15), (2.3, 0.5, 0.7), P['steel'], 0.1))
    free.append(box("I_medcab", (-1.2, 3.6, F2 + 1.0), (1.0, 0.5, 2.0), P['furn'], 0.03))
    # bunks
    for i, x in enumerate((5.2, 7.8)):
        for j, z in enumerate((0.35, 1.45)):
            free.append(box(f"I_bunk{i}{j}", (x, 3.2, F2 + z), (2.1, 0.95, 0.3), P['soft'], 0.04))
        free.append(box(f"I_bunkpost{i}", (x - 1.05, 3.2, F2 + 1.0), (0.08, 0.95, 2.0), P['steel'], 0.0))
    # captain's cabin
    free.append(box("I_cbed", (10.6, 3.0, F2 + 0.3), (2.2, 1.4, 0.6), P['soft'], 0.06))
    free.append(box("I_desk", (11.5, 0.2, F2 + 0.4), (0.9, 1.3, 0.8), P['furn'], 0.02))
    # upper lift room: emergency suit lockers on the far wall
    free += locker_row("I_esuit", 12.8, 3, 2.75, F2, w=0.75, d=0.55, step=0.8)
    # side bays: floor + racks inside, doors slid open
    for s in (-1, 1):
        free.append(box(f"I_bayfloor{s}", (-6.0, s * 7.7, F2 - 0.07), (13.0, 2.6, 0.2), P['floor'], 0.0))
        free.append(box(f"I_bayrack{s}", (-6.0, s * 8.5, F2 + 0.8), (5.0, 0.6, 1.6), P['crate'], 0.03))
        free.append(box(f"I_baydoor{s}", (-7.3, s * 6.1, F2 + 1.05), (2.6, 0.1, 2.1), P['orange'], 0.0))
    # far-wall furniture moves out with the wider hull (+1.4 m)
    bpy.context.view_layer.update()
    for o in free:
        if o.name.startswith(("I_lift", "I_shield", "I_fuel", "I_qd", "I_bay", "I_step", "I_sill", "I_sensor", "I_avdesk")): continue
        cy = (o.matrix_world @ (sum((v.co for v in o.data.vertices), Vector()) / max(1, len(o.data.vertices)))).y
        if cy > 1.45: o.location.y += 1.4
    for nm, p1, p2 in PIPES: free.append(beam(nm, p1, p2, 0.18, 0.18, P['orange'], 0.0))
    free.append(TRAY)
    return clip, free

# ------------------------------------------------------------------ build
def box_cut(name, x0, x1, y0, y1, z0, z1, m=None):
    return prism(name, [(y0, z0), (y1, z0), (y1, z1), (y0, z1)], x0, x1, m or P['wall'])

def cy_of(o):
    return sum((o.matrix_world @ v.co).y for v in o.data.vertices) / max(1, len(o.data.vertices))

def art_parts(objs):
    """round 13 art on what the cutaway keeps whole: pod intakes + rectangular nozzles + cores (art.engine_art)."""
    import art, art_look
    art.CUTMAT = None; art.ATTACH.clear(); art.HOST.clear()
    PA = dict(P); PA.update(art.mats()); PA['paint'] = bpy.data.materials["paint"]; PA['olive'] = bpy.data.materials["olive"]
    PA['gun'] = bpy.data.materials["gun"]; PA['fan'] = bpy.data.materials["fanmetal"]
    names = [o.name for o in objs]; before = {o.name for o in bpy.data.objects}
    for s in (-1, 1):
        art.engine_art(PA, "A_fpod", s, a2.FPOD); art.engine_art(PA, "A_rpod", s, a2.RPOD)
    art.place_all()
    objs[:] = [bpy.data.objects[n] for n in names if n in bpy.data.objects] + \
              [o for o in bpy.data.objects if o.name not in before and o.type in ('MESH', 'LIGHT')]

def build(level):
    clear(); LABELS.clear()
    objs = a2.body(P)
    bake(objs)
    if ART: art_parts(objs)
    for o in list(objs):
        if o.name.endswith("_cut") or o.name in ("A_hull", "A_nose") or (level != "out" and o.name == "A_sterndoor"):
            objs.remove(o); bpy.data.objects.remove(o, do_unlink=True)
    hull = hull_loft("C_hull", P['paint'], 0.15); a2.underpaint(hull, P)
    objs.append(hull)
    extra = []
    if level != "out":
        sol = hull_loft("C_solid", None, 0.0); sol.hide_render = True; sol.display_type = 'WIRE'
        inner = inner_loft("C_inner", P['wall'])
        inner.hide_render = True; inner.display_type = 'WIRE'
        boolean(hull, inner)
        cut = {}   # object-name prefix -> list of room cutters
        SKIPC = next((a[6:].split(",") for a in sys.argv if a.startswith("skipc=")), [])
        def add(prefixes, c):
            if any(k in c.name for k in SKIPC): return
            for p in prefixes: cut.setdefault(p, []).append(c)
        sc_ = a2.stern_cutter(P); sc_.name = "cut_stern10"; a2.CUTS.remove(sc_)
        if "nostern" not in sys.argv: add(["C_hull"], sc_)
        for s in (-1, 1):
            ys = lambda a, b: (min(s * a, s * b), max(s * a, s * b))
            add(["C_hull", f"A_bay{s}"], box_cut(f"cut_baydoor{s}", -5.9, -3.3, *ys(5.6, 7.0), F2, F2 + 2.1))
            add(["C_hull", f"A_bay{s}"], box_cut(f"cut_bayroom{s}", -12.6, 0.6, *ys(6.5, 8.75), F2, 8.45))
            add([f"A_fspon{s}"], box_cut(f"cut_shieldbay{s}", 6.6, 12.6, *ys(6.6, 9.4), 5.0, 6.55))
            add(["C_hull", f"A_fspon{s}"], box_cut(f"cut_shieldtube{s}", 7.0, 8.0, *ys(5.6, 7.4), 5.45, 6.45))
            add(["C_hull", f"A_fuelbay{s}"], box_cut(f"cut_fuelbay{s}", -14.0, -8.0, *ys(6.6, 8.45), 2.55, 4.45))
            add(["C_hull", f"A_fuelbay{s}"], box_cut(f"cut_fueltube{s}", -10.9, -10.0, *ys(5.6, 7.4), 2.6, 3.6))
            add(["C_hull", f"A_rstrut{s}"], box_cut(f"cut_pycrawl{s}", -21.6, -20.4, *ys(5.6, 11.2), 8.25, 8.95))
        shaft = box_cut("cut_shaft", LIFT_X - LIFT_W / 2, LIFT_X + LIFT_W / 2, -LIFT_W / 2, LIFT_W / 2, -1.0, CH_TOP)
        chamber = box_cut("cut_chamber", LIFT_X - 1.3, LIFT_X + 1.3, -1.45, 1.45, 8.45, CH_TOP)
        add(["C_hull", "I_floor1", "I_floor2", "A_deck", "A_lockhump"], shaft)
        add(["C_hull", "A_deck", "A_lockhump"], chamber)
        clip, free = interior(level)
        for o in clip: boolean(o, sol, 'INTERSECT')
        bake(clip)
        # the dollhouse cut: everything above the ceiling, and near-side walls above waist height
        if level == "sec":
            zc, zw = 80, -5
            dh = prism("cut_dollhouse", [(-60, -5), (0.0, -5), (0.0, 80), (-60, 80)], -80, 80, P['sect'])
            pred = lambda c: c.y < 0
        else:
            zc, zw = (C1 - 0.05, F1 + WAIST) if level == "low" else (C2, F2 + WAIST)
            dh = prism("cut_dollhouse", [(-60, zw), (YCUT, zw), (YCUT, zc), (60, zc), (60, 80), (-60, 80)], -80, 80, P['sect'])
            pred = lambda c: c.z > zc or (c.z > zw and c.y < YCUT)
        def fb(o):
            bm = bmesh.new(); bm.from_mesh(o.data); mw = o.matrix_world
            if level == "sec":
                bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, 0), plane_no=(0, -1, 0), clear_outer=True)
            else:
                bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, zc), plane_no=(0, 0, 1), clear_outer=True)
                dead = [f for f in bm.faces if pred(mw @ f.calc_center_median())]
                bmesh.ops.delete(bm, geom=dead, context='FACES')
            bm.to_mesh(o.data); bm.free()
        FALLBACK[0] = fb
        farcut = {}
        for nm, z in ():
            farcut[nm] = prism(f"cut_far_{nm}", [(-60, z), (60, z), (60, 80), (-60, 80)], -80, 80, P['sect'])
        extra = clip + free
        FAR_KEEP = ("A_fpod", "A_rpod", "A_fcheek", "A_rcheek", "A_fstrut", "A_rstrut", "A_fspon", "A_rspon", "A_fuelbay", "A_fbay", "A_rbay", "A_rcs")
        NEAR_HIDE = ("A_fpod-1", "A_rpod-1", "A_fcheek-1", "A_rcheek-1", "A_fstrut-1", "A_rstrut-1", "A_fspon-1", "A_rspon-1")
        for o in list(objs):
            if o.name.startswith(NEAR_HIDE): objs.remove(o); bpy.data.objects.remove(o, do_unlink=True)
        bake([hull])
        hcs = [c for p, cs in cut.items() if p == "C_hull" for c in cs]
        if level == "sec":
            dh2 = prism("cut_dollhouse2", [(-60, -5), (0.013, -5), (0.013, 80), (-60, 80)], -80, 80, P['sect'])
        else:
            zw2, zc2 = zw + 0.023, zc + 0.011
            dh2 = prism("cut_dollhouse2", [(-60, zw2), (YCUT + 0.017, zw2), (YCUT + 0.017, zc2), (60, zc2), (60, 80), (-60, 80)], -80, 80, P['sect'])
        import bmesh as _bm
        keep_me = hull.data.copy()
        done_dh = False
        for order in ("dh_first", "dh_last"):
            hull.data = keep_me.copy()
            seq = ([dh] + hcs) if order == "dh_first" else (hcs + [dh])
            for c in seq:
                if seq_apply(hull, [c]): 
                    if c is dh: done_dh = True
                    continue
                if c is dh and seq_apply(hull, [dh2]): done_dh = True
            if done_dh: print("hull dollhouse ok,", order, flush=True); break
        if not done_dh: FALLBACK[0](hull)
        for o in objs + extra:
            if o.type != 'MESH' or o.hide_render or o.name == "C_hull": continue
            for p, cs in cut.items():
                if o.name == p or o.name.startswith(p) and not o.name[len(p):len(p) + 1].isdigit():
                    for c in cs: boolean(o, c)
            if cy_of(o) > 3.0 and o.name.startswith(FAR_KEEP):   # far-side gear + engines stay whole, bays open on top
                continue
            if is_open(o): cut_open(o, pred)
            else: boolean(o, dh)
        bake(objs + extra)
        if level != "sec":   # far-side bays + crawlways open on top (plane cut; these meshes don't take a clean boolean)
            for nm, z in (("A_fspon1", 6.5), ("A_fuelbay1", 4.4), ("A_rstrut1", 8.6)):
                o = bpy.data.objects.get(nm)
                if o is None: continue
                bm = bmesh.new(); bm.from_mesh(o.data)
                bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, z), plane_no=(0, 0, 1), clear_outer=True)
                bm.to_mesh(o.data); bm.free()
        for o in [o for o in bpy.data.objects if o.name.startswith(("cut_", "C_solid", "C_inner"))]:
            bpy.data.objects.remove(o, do_unlink=True)
    allo = [o for o in objs + extra if o.name in bpy.data.objects]
    a2.lift_all(allo, a2.LIFT)
    M = a2.kneel_matrix(1.0)
    bpy.context.view_layer.update()
    for o in allo:
        if o.parent is None: o.matrix_world = M @ o.matrix_world
    a2.bay_doors(P, 1.0, a2.LIFT, M)
    a2.legs(P, 0.0, 0.0, 0.0, M)
    a2.ramp(P, 0.0, 0.0, M)
    if level != "out":   # near-side legs + doors: rear hidden (haunch is cut away), front get the waist cut
        zw = (F1 if level == "low" else F2) + WAIST + DZ
        wc = prism("cut_world", [(-60, zw), (-2.0, zw), (-2.0, 80), (-60, 80)], -80, 80, P['sect'])
        for o in list(bpy.data.objects):
            if o.type != 'MESH': continue
            near = o.name.startswith(("LEG_", "A_fbay-1_door", "A_rbay-1_door")) and cy_of(o) < -2.0
            if near:   # near pods are hidden inside, so their legs + doors go too
                bpy.data.objects.remove(o, do_unlink=True); continue
            if near: boolean(o, wc)
    return [(d, k, t, (x, y, z + DZ)) for d, k, t, (x, y, z) in LABELS]

def person(x, y, zf, rot=0.0):
    for o in kit.captain(x, y, rot): o.location.z += zf

HOLD = bpy.data.materials.new("holdout_all"); HOLD.use_nodes = True
_hn = HOLD.node_tree; [_hn.nodes.remove(n) for n in list(_hn.nodes) if n.type == 'BSDF_PRINCIPLED']
_hn.links.new(_hn.nodes.new("ShaderNodeHoldout").outputs[0], _hn.nodes["Material Output"].inputs[0])
def paint_pass(path, rx):
    """round 14: the locked look. Pass 1 shaded (no lines), pass 2 thin warm lines only, then the numpy paint filter."""
    import art_look, paint_look
    art_look.apply_livery("factory")
    for m in list(bpy.data.materials): paint_look.rebuild(m)
    ls.linestyle.color = paint_look.WARM_INK; ls.linestyle.thickness = 1.0
    sc.render.line_thickness = 0.6 + 0.6 * rx / 1000
    st = sc.render.image_settings; st.media_type = 'MULTI_LAYER_IMAGE'; st.file_format = 'OPEN_EXR_MULTILAYER'; st.color_depth = '16'
    exr, lexr = path[:-4] + ".exr", path[:-4] + "_ln.exr"
    sc.render.use_freestyle = False; sc.render.filepath = exr; bpy.ops.render.render(write_still=True)
    vl = sc.view_layers[0]; keep = (sc.cycles.samples, sc.cycles.use_denoising)
    sc.cycles.samples, sc.cycles.use_denoising = 1, False
    vl.material_override = HOLD; sc.render.use_freestyle = True; sc.render.filepath = lexr
    g = bpy.data.objects.get("ground"); g.hide_render = True
    bpy.ops.render.render(write_still=True)
    g.hide_render = False; vl.material_override = None; sc.cycles.samples, sc.cycles.use_denoising = keep
    paint_look.post(exr, path, max(1, round(rx / 600)), keep_alpha=True, lines_exr=lexr)
    os.remove(exr); os.remove(lexr)
    st.media_type = 'IMAGE'; st.file_format = 'PNG'; st.color_depth = '8'

def shoot(path, d, tgt, osz, rx, ry, labels=(), up_top=False):
    d = Vector(d).normalized(); tgt = Vector(tgt)
    cam.location = tgt + d * 150; cd.ortho_scale = osz
    cam.rotation_euler = (0, 0, 0) if up_top else (-d).to_track_quat('-Z', 'Y').to_euler()
    sc.render.resolution_x, sc.render.resolution_y = rx, ry
    sc.render.line_thickness = 1.5 * rx / 1600 + 0.4
    bpy.context.view_layer.update(); sc.render.filepath = path
    if ART: paint_pass(path, rx)
    else: bpy.ops.render.render(write_still=True)
    px = lambda p: (lambda v: [round(v.x * rx, 1), round((1 - v.y) * ry, 1)])(world_to_camera_view(sc, cam, Vector(p)))
    return {"w": rx, "h": ry, "labels": [[k, t, px(p)] for _, k, t, p in labels]}

info = {}
jpath = f"{OUT}/cut.json"
if os.path.exists(jpath): info = json.load(open(jpath))
TG = (0.5, 0, 4.0)
R = (1100, 760) if FAST else (1600, 1100)
for level in ONLY:
    labs = build(level)
    w1, w2 = F1 + DZ, F2 + DZ
    person(-33.0, -1.2, 0.0)
    if level == "out":
        person(-28.0, 0.6, 1.1)
    if level == "low":
        person(-27.4, 0.6, 1.1); person(-16.0, -1.5, w1); person(4.5, -3.6, w1); person(16.0, -2.6, w1); person(21.6, -0.8, AV_F + DZ)
    if level == "up":
        person(-17.0, 4.9, w2); person(-7.0, -3.8, w2); person(14.0, -3.4, w2)
    if level == "sec":
        person(LIFT_X, 0.4, 0.25 + 0.12 + DZ); person(-15.0, 0.6, w1); person(21.6, 0.6, AV_F + DZ); person(24.0, 0.4, w2)
    labs = [l for l in labs if l[0] == level]
    if level == "sec":
        info["sec"] = shoot(f"{OUT}/C_sec.png", (0.0, -1.0, 0.22), (1.0, 0, 5.2), 64, 1600, 760, labs)
    else:
        info[level] = shoot(f"{OUT}/C_{level}.png", GC, TG, 64, *R, labs if level != "out" else [])
    if level in ("low", "up") and not FAST:
        info[level + "_top"] = shoot(f"{OUT}/C_{level}_top.png", (0, 0, 1), (-0.5, 0, 0), 74, 1600, 880, labs, up_top=True)
        wz = w1 if level == "low" else w2
        info[level + "_aft"] = shoot(f"{OUT}/C_{level}_aft.png", GC, (-13, -1, wz + 1), 30, 1400, 1000, labs)
        info[level + "_fwd"] = shoot(f"{OUT}/C_{level}_fwd.png", GC, (13, 0, wz + 1), 30, 1400, 1000, labs)
    json.dump(info, open(jpath, "w"), indent=1)
    print("done", level, flush=True)
