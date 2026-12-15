# Brask galley + mess deck (upper deck x -12..-2, round 10 hull) built from the interior kit, "Painted + thin lines".
# blender -b --factory-startup -P galley_pc.py -- galley <day|night> <outdir> [fast] [blend] [checkonly]
import sys, os, math, random
ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
RUG = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, RUG)
import bpy, bmesh
from mathutils import Vector
import kit, a2, paint_look
from kit import box, beam, mat, _obj

ROOM = ARGS[0] if ARGS else "galley"
LIGHT = ARGS[1] if len(ARGS) > 1 else "day"
FAST = "fast" in ARGS
OUT = next((a for a in ARGS[2:] if a not in ("fast", "blend", "checkonly") and not a.startswith("zoom:")), os.path.join(RUG, "out")); os.makedirs(OUT, exist_ok=True)
random.seed(7)

bpy.ops.wm.read_homefile(use_empty=True)
sc = bpy.context.scene
coll = bpy.data.collections.new("noink"); sc.collection.children.link(coll)
sc.render.engine = 'CYCLES'
try:
    cp = bpy.context.preferences.addons['cycles'].preferences; cp.compute_device_type = 'OPTIX'; cp.get_devices()
    for dv in cp.devices: dv.use = dv.type == 'OPTIX'
    used = [dv.name for dv in cp.devices if dv.use]; sc.cycles.device = 'GPU' if used else 'CPU'; print("GPU:", used)
except Exception as e:
    print("GPU setup failed, CPU:", e); sc.cycles.device = 'CPU'
sc.cycles.samples = 8 if FAST else 64
sc.cycles.use_denoising = True; sc.cycles.max_bounces = 4
world = bpy.data.worlds.new("w"); sc.world = world; world.use_nodes = True
sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", 'SUN')); sc.collection.objects.link(sun)
cd = bpy.data.cameras.new("cam"); cd.type = 'ORTHO'; cd.clip_end = 600
cam = bpy.data.objects.new("cam", cd); sc.collection.objects.link(cam); sc.camera = cam
GROUND = paint_look.ground(coll)
kit.MATS.clear(); P = kit.palette()
DZ = a2.LIFT - a2.KNEEL_F            # pre-lift z -> world z (landed, kneeling)
F1, F2, C1, C2 = 2.4, 5.4, 5.1, 8.4
GC = Vector((-math.cos(math.radians(35)) * math.cos(math.radians(45)), -math.cos(math.radians(35)) * math.sin(math.radians(45)), math.sin(math.radians(35))))

# ---- materials (real material colours, see the locked look)
M = dict(
    skin=mat("paint", (0.66, 0.64, 0.59)),          # outer hull off-white
    olive=mat("olive", (0.33, 0.35, 0.25)),
    sect=mat("sect", (0.13, 0.115, 0.105), 0.9),     # cut faces (poche)
    wall=mat("wallpanel", (0.60, 0.61, 0.60)),       # inner lining panels, light grey
    rib=mat("gun", (0.27, 0.28, 0.30), 0.5),         # gunmetal frames
    deck=mat("deckplate", (0.42, 0.42, 0.41), 0.6),
    grate=mat("grate", (0.20, 0.205, 0.21), 0.5),
    crate=mat("orange", (0.86, 0.36, 0.06), 0.65),   # hi-vis orange, matches the hull tabs
    cframe=mat("cframe", (0.18, 0.18, 0.19), 0.5),
    strap=mat("strap", (0.10, 0.10, 0.11), 0.8),
    yellow=mat("hazard", (0.85, 0.66, 0.10), 0.6),
    pipeR=mat("piper", (0.55, 0.17, 0.12), 0.5), pipeB=mat("pipeb", (0.20, 0.32, 0.45), 0.5),
    pipeS=mat("steel", (0.55, 0.56, 0.58), 0.4), cable=mat("cable", (0.08, 0.08, 0.085), 0.8),
    rubber=mat("rubber", (0.07, 0.07, 0.075), 0.9), seat=mat("seat", (0.30, 0.25, 0.20), 0.8),
    red=mat("firered", (0.75, 0.08, 0.06), 0.4), white=mat("cowl", (0.86, 0.86, 0.84)),
    dark=mat("dark", (0.16, 0.165, 0.17)), glass=mat("glass", (0.35, 0.47, 0.52), 0.05, 0.25))

def emit(name, col, strength):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name); m.use_nodes = True
    p = m.node_tree.nodes.get("Principled BSDF"); p.inputs["Base Color"].default_value = (*col, 1)
    p.inputs["Emission Color"].default_value = (*col, 1); p.inputs["Emission Strength"].default_value = strength
    return m
NIGHT = LIGHT == "night"
M['lamp'] = emit("lampglow", (1.0, 0.80, 0.55), 9.0 if NIGHT else 3.0)
M['scrT'] = emit("screen_t", (0.25, 0.75, 0.70), 2.5)
M['scrA'] = emit("screen_a", (1.0, 0.55, 0.15), 2.5)
M['led'] = emit("led_g", (0.3, 1.0, 0.4), 4.0)
M['ledR'] = emit("led_r", (1.0, 0.15, 0.1), 4.0); M['ledW'] = emit("led_w", (1.0, 0.95, 0.85), 3.0)
M['scrB'] = emit("screen_b", (0.35, 0.6, 1.0), 2.2)
paint_look.SKIP.update({"lampglow", "screen_t", "screen_a", "led_g", "led_r", "led_w", "screen_b", "glass", "sect", "cable", "strap", "hazard"})

def ring_at(x):
    S = a2.ALL_SECS
    for (x0, r0), (x1, r1) in zip(S, S[1:]):
        if x0 <= x <= x1:
            t = (x - x0) / (x1 - x0); return [(a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t) for a, b in zip(r0, r1)]
    return S[0][1] if x < S[0][0] else S[-1][1]

def offset_ring(pts, t):
    n = len(pts); Pv = [Vector(p) for p in pts]
    area = sum(Pv[i].x * Pv[(i + 1) % n].y - Pv[(i + 1) % n].x * Pv[i].y for i in range(n)); sgn = 1 if area > 0 else -1
    nrm = lambda a, b: (lambda d: Vector((-d.y, d.x)) * sgn)((b - a).normalized())
    out = []
    for i in range(n):
        a, b, c = Pv[i - 1], Pv[i], Pv[(i + 1) % n]; n1, n2 = nrm(a, b), nrm(b, c); m = (n1 + n2).normalized()
        out.append(tuple(b + m * (t / max(0.35, m.dot(n1)))))
    return out

def annulus(bm, xs, rin, rout):
    """closed tube between two rings (callables x -> ring) over stations xs."""
    rings = [([bm.verts.new((x, y, z)) for y, z in rout(x)], [bm.verts.new((x, y, z)) for y, z in rin(x)]) for x in xs]
    n = len(rings[0][0])
    for (oa, ia), (ob, ib) in zip(rings, rings[1:]):
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new((oa[i], oa[j], ob[j], ob[i])); bm.faces.new((ia[j], ia[i], ib[i], ib[j]))
    for (o_, i_), flip in ((rings[0], True), (rings[-1], False)):
        for i in range(n):
            j = (i + 1) % n; q = (o_[i], o_[j], i_[j], i_[i]); bm.faces.new(tuple(reversed(q)) if flip else q)

def boolean(o, cutter, op='DIFFERENCE'):
    md = o.modifiers.new(cutter.name, 'BOOLEAN'); md.operation = op; md.solver = 'EXACT'; md.object = cutter
    md.material_mode = 'TRANSFER'

def cutter(name, x0, x1, y0, y1, z0, z1):
    o = box(name, ((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), (x1 - x0, y1 - y0, z1 - z0), M['sect'], 0.0)
    o.hide_render = True; o.display_type = 'WIRE'; return o

def apply_mods(o):
    bpy.context.view_layer.update(); dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(o.evaluated_get(dg)); o.modifiers.clear(); o.data = me

SLOPE = [None]   # (xa, za, xb, zb): extra sloped roof cut for the nose
GHOSTS = {}
def ghost_of(o):
    """uncut copy, invisible to the camera but still blocking light: the room is lit as if the cut parts were there."""
    g = o.copy(); g.data = o.data.copy(); g.name = o.name + "_ghost"; coll.objects.link(g)
    g.visible_camera = False; GHOSTS[o.name] = g; return g

def dollhouse(o, x0, x1, floor, top, below=None):
    """roof off above `top`; near side (y < 0.3) cut to waist height above `floor`."""
    ghost_of(o)
    cs = [cutter("cutTop", x0 - 5, x1 + 5, -20, 20, top, 30), cutter("cutNear", x0 - 5, x1 + 5, -20, 0.3, floor + 1.2, 30)]
    if below is not None: cs.append(cutter("cutBelow", x0 - 5, x1 + 5, -20, 20, -5, below))
    if SLOPE[0]:
        xa, za, xb, zb = SLOPE[0]; a_ = math.atan2(za - zb, xb - xa); n = Vector((math.sin(a_), 0, math.cos(a_)))
        p = Vector(((xa + xb) / 2, 0, (za + zb) / 2)) + n * 5
        c = box("cutSlope", (0, 0, 0), (14, 40, 10), M['sect'], 0.0); c.location = p; c.rotation_euler.y = a_
        c.hide_render = True; cs.append(c)
    for c in cs: boolean(o, c)
    apply_mods(o)
    for c in cs: bpy.data.objects.remove(c, do_unlink=True)

def near_ok(z, y, floor):
    return y > 0.3 or z < floor + 1.2

def rot(o, axis, ang):
    """rotate a world-built box about its own centre."""
    me = o.data; c = sum((v.co for v in me.vertices), Vector()) / len(me.vertices)
    for v in me.vertices: v.co -= c
    o.location = c; setattr(o.rotation_euler, axis.lower(), ang); return o

PROPS = []
def keep(o):
    PROPS.append(o); return o

# ---- shell with ribs: hull skin (outer paint, sect cut, inner lining) + gunmetal ring frames
def shell(x0, x1, floor, top, rib_xs, lining=0.32, portal=None, stern_open=None, fwd_hatch=None, aft_hatch=None):
    xs = sorted(set([x0, x1] + [x for x, _ in a2.ALL_SECS if x0 < x < x1]))
    bm = bmesh.new(); annulus(bm, xs, lambda x: offset_ring(ring_at(x), lining), ring_at)
    sk = _obj("skin", bm, M['skin']); skin_mats(sk, lining)
    dollhouse(sk, x0, x1, floor, top)
    bm = bmesh.new()
    for x in rib_xs:
        r0 = offset_ring(ring_at(x), lining - 0.02); r1 = offset_ring(ring_at(x), lining + 0.28)
        annulus(bm, [x - 0.16, x + 0.16], lambda _x, r=r1: r, lambda _x, r=r0: r)
    rb = _obj("ribs", bm, M['rib']); dollhouse(rb, x0, x1, floor, top, below=floor + 0.01)
    return sk, rb

def skin_mats(o, lining):
    """outer faces paint, inner lining faces light panel grey (cut faces get 'sect' from the cutters)."""
    me = o.data; me.materials.append(M['wall']); c = Vector((0, 0, 5.8))
    for f in me.polygons:
        ctr = f.center; d = Vector((0, ctr.y, ctr.z)) - Vector((0, 0, 5.8))
        if f.normal.dot(Vector((0, d.y, d.z)).normalized()) < -0.3: f.material_index = 1

def bulkhead(name, x, floor, top, lining, opening=None, t=0.3):
    """flat bulkhead filling the inner ring at x, with an optional (y0, y1, z0, z1) opening."""
    r = offset_ring(ring_at(x), lining)
    bm = bmesh.new(); a = [bm.verts.new((x - t / 2, y, z)) for y, z in r]; b = [bm.verts.new((x + t / 2, y, z)) for y, z in r]
    n = len(a)
    for i in range(n):
        j = (i + 1) % n; bm.faces.new((a[i], a[j], b[j], b[i]))
    bm.faces.new(list(reversed(a))); bm.faces.new(b); bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    o = _obj(name, bm, M['wall'])
    if opening:
        y0, y1, z0, z1 = opening; c = cutter(name + "_op", x - 1, x + 1, y0, y1, z0, z1); boolean(o, c); apply_mods(o)
        bpy.data.objects.remove(c, do_unlink=True)
    dollhouse(o, x - 2, x + 2, floor, top); return o

def deck(name, x0, x1, z, lining, grate_y=None, hole=None):
    """deck plate at z filling the inner ring width; grating strips along both sides."""
    def wid(x):
        r = offset_ring(ring_at(x), lining); best = 0
        for (y0, z0), (y1, z1) in zip(r, r[1:] + r[:1]):
            if (z0 - z) * (z1 - z) <= 0 and z0 != z1: best = max(best, abs(y0 + (y1 - y0) * (z - z0) / (z1 - z0)))
        return best
    w0, w1 = wid(x0 + 0.01), wid(x1 - 0.01)
    bm = bmesh.new()
    vs = [bm.verts.new(v) for v in ((x0, -w0, z - 0.25), (x1, -w1, z - 0.25), (x1, w1, z - 0.25), (x0, w0, z - 0.25))]
    f = bm.faces.new(vs); r = bmesh.ops.extrude_face_region(bm, geom=[f])
    for v in [e for e in r['geom'] if isinstance(e, bmesh.types.BMVert)]: v.co.z += 0.25
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    o = _obj(name, bm, M['deck'])
    if hole:
        c = cutter(name + "_hole", *hole, z - 1, z + 1); boolean(o, c); apply_mods(o); bpy.data.objects.remove(c, do_unlink=True)
    return o, min(w0, w1)

def grate_strip(name, x0, x1, y0, y1, z, step=0.5):
    """grating: dark recessed tray + thin bars."""
    keep(box(name + "_tray", ((x0 + x1) / 2, (y0 + y1) / 2, z - 0.06), (x1 - x0, y1 - y0, 0.1), M['grate'], 0.0))
    n = int((x1 - x0) / step)
    for i in range(n + 1):
        x = x0 + i * (x1 - x0) / n; keep(box(f"{name}_b{i}", (x, (y0 + y1) / 2, z - 0.01), (0.05, y1 - y0, 0.03), M['rib'], 0.0))
    for k in range(4):
        y = y0 + (k + 0.5) * (y1 - y0) / 4; keep(box(f"{name}_l{k}", ((x0 + x1) / 2, y, z - 0.02), (x1 - x0, 0.03, 0.02), M['rib'], 0.0))

def pipe(name, pts, r, m, n=10):
    for i, (a, b) in enumerate(zip(pts, pts[1:])):
        a, b = Vector(a), Vector(b); d = b - a
        bpy.ops.mesh.primitive_cylinder_add(radius=r, depth=d.length, vertices=n, location=(a + b) / 2)
        o = bpy.context.object; o.rotation_euler = d.to_track_quat('Z', 'Y').to_euler(); o.data.materials.append(m); keep(o)
        for f in o.data.polygons: f.use_smooth = True

def cyl(name, c, r, h, m, axis='Z', n=16):
    bpy.ops.mesh.primitive_cylinder_add(radius=r, depth=h, vertices=n, location=c)
    o = bpy.context.object; o.name = name; o.data.materials.append(m)
    if axis == 'X': o.rotation_euler = (0, math.pi / 2, 0)
    if axis == 'Y': o.rotation_euler = (math.pi / 2, 0, 0)
    for f in o.data.polygons: f.use_smooth = True
    return keep(o)

def lamp(name, c, L, along='X', w=0.18):
    s = (L, w, 0.06) if along == 'X' else (w, L, 0.06)
    keep(box(name + "_h", (c[0], c[1], c[2] + 0.05), (s[0] + 0.1, s[1] + 0.1, 0.08), M['dark'], 0.01))
    keep(box(name, c, s, M['lamp'], 0.0))
    if True:
        ld = bpy.data.lights.new(name + "_L", 'AREA'); ld.shape = 'RECTANGLE'; ld.size, ld.size_y = s[0], s[1]
        ld.color = (1.0, 0.78, 0.52); ld.energy = (55 if ROOM == "hold" else 90) * max(s[0], s[1])
        lo = bpy.data.objects.new(name + "_L", ld); sc.collection.objects.link(lo); lo.location = (c[0], c[1], c[2] - 0.08)

def room_panel(name, c, facing):
    """standard room panel (same design in every room): dark housing, amber screen, 3 buttons."""
    fx, fy = facing
    keep(box(name, c, (0.06 if fx else 0.42, 0.42 if fx else 0.06, 0.55), M['dark'], 0.02))
    sc_ = (c[0] + fx * 0.04, c[1] + fy * 0.04, c[2] + 0.08)
    keep(box(name + "_s", sc_, (0.02 if fx else 0.3, 0.3 if fx else 0.02, 0.22), M['scrA'], 0.0))
    for k in (-1, 0, 1):
        o = (k * 0.1 if not fx else 0, k * 0.1 if fx else 0)
        keep(box(f"{name}_b{k}", (sc_[0] + o[0], sc_[1] + o[1], c[2] - 0.15), (0.05 if fx else 0.06, 0.06 if fx else 0.05, 0.05), M['led'] if k == 0 else M['yellow'], 0.0))

def fire_station(name, c, fy=1):
    keep(box(name + "_bd", c, (0.5, 0.05, 0.8), M['red'], 0.02))
    cyl(name + "_ext", (c[0], c[1] - fy * 0.12, c[2] - 0.05), 0.09, 0.55, M['red'])
    keep(box(name + "_sign", (c[0], c[1] - fy * 0.03, c[2] + 0.55), (0.3, 0.02, 0.2), M['white'], 0.0))

def grab_rail(name, a, b, standoff_axis='z', h=0.08):
    a, b = Vector(a), Vector(b); pipe(name, [a, b], 0.025, M['yellow'], 8)
    n = max(2, int((b - a).length / 0.9) + 1)
    for i in range(n):
        p = a + (b - a) * (i / (n - 1))
        off = Vector((0, 0, h)) if standoff_axis == 'z' else Vector((0, h if standoff_axis == 'y' else -h, 0))
        pipe(f"{name}_s{i}", [p, p + off], 0.02, M['rib'], 6)

def crate(name, size, c, rot=0.0):
    """standard crate S/M/L: orange shell, gunmetal corner frame, recessed side panel, handle slots."""
    L, W, H = {"S": (0.6, 0.6, 0.6), "M": (1.2, 0.8, 0.8), "L": (2.4, 1.2, 1.2)}[size]
    x, y, z = c
    keep(box(name, (x, y, z + H / 2), (L - 0.06, W - 0.06, H - 0.06), M['crate'], 0.03))
    e = 0.07
    for sx in (-1, 1):
        for sy in (-1, 1):
            keep(box(f"{name}_v{sx}{sy}", (x + sx * (L / 2 - e / 2), y + sy * (W / 2 - e / 2), z + H / 2), (e, e, H), M['cframe'], 0.01))
        keep(box(f"{name}_ex{sx}", (x, y + sx * (W / 2 - e / 2), z + e / 2), (L, e, e), M['cframe'], 0.01))
        keep(box(f"{name}_et{sx}", (x, y + sx * (W / 2 - e / 2), z + H - e / 2), (L, e, e), M['cframe'], 0.01))
        keep(box(f"{name}_ey{sx}", (x + sx * (L / 2 - e / 2), y, z + H - e / 2), (e, W, e), M['cframe'], 0.01))
        keep(box(f"{name}_eyb{sx}", (x + sx * (L / 2 - e / 2), y, z + e / 2), (e, W, e), M['cframe'], 0.01))
    # stencil band + size code block on the long side
    keep(box(f"{name}_band", (x, y - W / 2 + 0.01, z + H * 0.62), (L * 0.5, 0.02, H * 0.12), M['white'], 0.0))
    keep(box(f"{name}_band2", (x, y + W / 2 - 0.01, z + H * 0.62), (L * 0.5, 0.02, H * 0.12), M['white'], 0.0))
    return H

def strap_over(name, x0, x1, y, zt, z0, w=0.06):
    """ratchet strap across a stack (along x), down to floor rings."""
    keep(box(name + "_t", ((x0 + x1) / 2, y, zt + 0.015), (x1 - x0, w, 0.03), M['strap'], 0.0))
    for x in (x0, x1):
        keep(box(f"{name}_{x}", (x, y, (zt + z0) / 2), (0.03, w, zt - z0), M['strap'], 0.0))
    keep(box(name + "_rat", ((x0 + x1) / 2, y, zt + 0.05), (0.18, 0.09, 0.06), M['yellow'], 0.01))

def person(x, y, z, rot=0.0, suit='white'):
    objs = kit.captain(0, 0)
    for o in objs:
        o.location.z += z
        if suit == 'olive' and o.data.materials and o.data.materials[0].name == "cowl": o.data.materials[0] = M['olive']
        o.rotation_euler.z = rot
        v = Vector(o.location); v.rotate(o.rotation_euler); o.location = (x + v.x, y + v.y, v.z)
        keep(o)
    return objs


# ================================================================== GALLEY + MESS DECK (upper deck, x -12 .. -2)
# Built from the Brask interior kit (parts.py / parts2.py / parts3.py, klib) placed into the round 10 hull.
import parts3 as P3, parts as P1m, parts2 as P2m
from mathutils import Matrix
KM = P3.mats()                      # kit materials (klib)
P3.hull_bay = lambda m, W=1.5, deck=1.3, mid_rib=False: W   # parts sit on our own far wall, not their display bay

RX0, RX1 = -12.0, -2.0              # room ends (bulkhead centres)
YN, YF = -2.3, 6.4                  # near wall (corridor side) / far wall back = against the hull ribs (round 2: portholes)
KOFF = YF - P3.BACK                 # kit y -> ship y on the far wall
CEIL = 2.45                         # clear height at the crown (kit PROF top)
RIBS = [-11.25, -9.75, -8.25, -6.75, -5.25, -3.75, -2.6]
BAYS = [-10.5, -9.0, -7.5, -6.0, -4.5, -3.15]

def kit_place(fn, x, y, rotz=0.0, z=None, *a):
    """run a kit builder (local: wall face at -y, floor z 0) and move what it made into the ship."""
    before = set(bpy.data.objects)
    out = fn(*a) if a else fn(KM)
    new = [o for o in bpy.data.objects if o not in before]
    bpy.context.view_layer.update()
    T = Matrix.Translation((x, y, F2 if z is None else z)) @ Matrix.Rotation(math.radians(rotz), 4, 'Z')
    for o in new:
        if o.parent is None: o.matrix_world = T @ o.matrix_world
        if o.type in ('MESH', 'CURVE'): PROPS.append(o)
    return new

def far(fn):
    """kit part on the far wall, centred at ship x."""
    return lambda x: kit_place(fn, x, KOFF)

def ghost_box(name, c, s):
    g = box(name, c, s, M['wall'], 0.0); coll.objects.link(g) if g.name not in coll.objects else None
    g.visible_camera = False; GHOSTS[name] = g; return g

def low_wall(name, x0, x1, y0, y1, h=1.2, gaps=()):
    """near-side wall cut at waist height: lining + olive kick band + dark section cap; full-height ghost blocks light."""
    segs = [(x0, x1, y0, y1)]
    for gx, gw in gaps:
        nxt = []
        for a, b, c, d in segs:
            if x1 - x0 >= y1 - y0:   # wall along x
                if a < gx - gw / 2 < b: nxt += [(a, gx - gw / 2, c, d), (gx + gw / 2, b, c, d)]
                else: nxt.append((a, b, c, d))
            else:
                if c < gx - gw / 2 < d: nxt += [(a, b, c, gx - gw / 2), (a, b, gx + gw / 2, d)]
                else: nxt.append((a, b, c, d))
        segs = nxt
    for i, (a, b, c, d) in enumerate(segs):
        cx, cy = (a + b) / 2, (c + d) / 2; sx, sy = b - a, d - c
        keep(box(f"{name}{i}", (cx, cy, F2 + h / 2), (sx, sy, h), KM['panel'], 0.01))
        keep(box(f"{name}{i}_cap", (cx, cy, F2 + h - 0.01), (sx + 0.01, sy + 0.01, 0.03), M['sect'], 0.0))
    ghost_box(name + "_ghost", ((x0 + x1) / 2, (y0 + y1) / 2, F2 + (h + CEIL) / 2 + 0.01), (x1 - x0, y1 - y0, CEIL - h))

def far_wall():
    """the curved hull-side lining of the kit (PROF): stands 0.9 m, then leans in 1.0 m over the room to the crown."""
    W = RX1 - RX0 - 0.3; xc = (RX0 + RX1) / 2
    before = set(bpy.data.objects)
    def mk(m):
        P3.skin_band(m, W, 0, 1, m['olive']); P3.skin_band(m, W, 1, 4, m['panel']); P3.skin_band(m, W, 4, 7, m['panel'])
        for (d, z) in (P3.PROF[1], P3.PROF[4]):
            P3.box(W, .03, .03, (0, P3.BACK - d - .045, z), m['frame_dk'], bevel=.004)
        for x in RIBS: P3.hull_rib(m, x - xc)
        z = 2.15; d = P3.wd(z) + .12      # crown runs clipped to the ribs
        P3.tube([(-W / 2, P3.BACK - d, z), (W / 2, P3.BACK - d, z)], .035, m['c2'], 0)
        P3.tube([(-W / 2, P3.BACK - d + .06, z + .08), (W / 2, P3.BACK - d + .06, z + .08)], .025, m['copper'], 0)
        P3.tube([(-W / 2, P3.BACK - d - .07, z - .07), (W / 2, P3.BACK - d - .07, z - .07)], .03, m['bluegrey'], 0)
    kit_place(mk, xc, KOFF)
    FARSKIN[:] = [o for o in bpy.data.objects if o not in before and o.name.startswith('sk')]

FARSKIN = []
def corner_chamfer(name, x_face, dirx, w=0.32):
    """real corner where the curved far wall meets a bulkhead: a 45 deg gunmetal corner panel that follows the wall's lean,
    with a lamp strip running up it and a trim on both seams."""
    bm = bmesh.new(); rows = []
    for d, z in P3.PROF[:-1]:
        y = YF - d - 0.02
        rows.append((bm.verts.new((x_face, y - w, F2 + z)), bm.verts.new((x_face + dirx * w, y, F2 + z))))
    for (a0, b0), (a1, b1) in zip(rows, rows[1:]): bm.faces.new((a0, b0, b1, a1))
    o = _obj(name, bm, M['rib']); sd = o.modifiers.new("s", 'SOLIDIFY'); sd.thickness = 0.04; sd.offset = 1; keep(o)
    for f in o.data.polygons: f.use_smooth = True
    # lamp strip up the straight part + seam trims
    for i in range(3):
        (d0, z0), (d1, z1) = P3.PROF[i], P3.PROF[i + 1]
        for t0, t1, m_, off in ((0.0, 1.0, KM['frame_dk'], 0.5),):   # plain seam strip (no glowing lamp in the corner)
            pa = Vector((x_face + dirx * w * off, YF - d0 - 0.02 - w * (1 - off), F2 + z0 + 0.05))
            pb = Vector((x_face + dirx * w * off, YF - d1 - 0.02 - w * (1 - off), F2 + z1))
            c = (pa + pb) / 2; v = pb - pa
            b = box(f"{name}_l{i}", (0, 0, 0), (0.05, 0.05, v.length), m_, 0.0); b.location = c
            b.rotation_euler = v.to_track_quat('Z', 'Y').to_euler(); keep(b)
    pts_a = [(x_face + 0.01 * dirx, YF - d - 0.02 - w, F2 + z) for d, z in P3.PROF[:-1]]
    pts_b = [(x_face + dirx * (w + 0.01), YF - d - 0.02, F2 + z) for d, z in P3.PROF[:-1]]
    P3.tube(pts_a, .025, KM['frame_dk'], 0); P3.tube(pts_b, .025, KM['frame_dk'], 0)
    # section cap on top of the corner, closing it up to the cut ceiling (no light slit at the crown)
    d, z = P3.PROF[-2]; y0 = YF - d - 0.02 - w - 0.03
    keep(box(name + "_cap", (x_face + dirx * (w + 0.06) / 2, (y0 + YF) / 2, F2 + z + 0.02), (w + 0.06, YF - y0, 0.05), M['sect'], 0.0))

def corner_post(name, x, y, h, s=0.3):
    """square corner post where two walls meet (section cap on top when it is cut)."""
    keep(box(name, (x, y, F2 + h / 2), (s, s, h), M['rib'], 0.03))
    keep(box(name + "_k", (x, y, F2 + 0.15), (s + 0.03, s + 0.03, 0.3), M['olive'], 0.01))
    keep(box(name + "_cap", (x, y, F2 + h - 0.01), (s + 0.01, s + 0.01, 0.03), M['sect'], 0.0))

def porthole(name, x, z, r=0.28):
    """round viewport (blueprint rule): hole through the far lining and the hull, gunmetal ring, bolts, thin glass."""
    yw = YF - P3.wd(z - F2) - 0.02
    for o in FARSKIN:
        bpy.ops.mesh.primitive_cylinder_add(radius=r, depth=3.0, vertices=28, location=(x, yw + 0.8, z), rotation=(math.pi / 2, 0, 0))
        c = bpy.context.object; c.hide_render = True; boolean(o, c); apply_mods(o); bpy.data.objects.remove(c, do_unlink=True)
    # light well through the hull, angled up toward the sky so daylight reaches the room (hidden behind the lining)
    for hn, y0 in (("skin", 6.6), ("ribs", 6.5)):          # the well goes through the hull skin and the hull frame behind the lining
        hs = bpy.data.objects.get(hn)
        if not hs: continue
        dsun = Vector((-0.53, 0.6, 0.6)).normalized()
        bpy.ops.mesh.primitive_cylinder_add(radius=r + 0.08, depth=4.0, vertices=28, location=Vector((x, yw, z)) + dsun * ((y0 - yw) / dsun.y + 2.0))
        c = bpy.context.object; c.rotation_euler = dsun.to_track_quat('Z', 'Y').to_euler(); c.hide_render = True
        boolean(hs, c); apply_mods(hs); bpy.data.objects.remove(c, do_unlink=True)
        # the cut on the open (non-manifold) hull leaves a cap disk where the cutter starts: remove it
        bm = bmesh.new(); bm.from_mesh(hs.data); mw = hs.matrix_world
        c0 = Vector((x, yw, z)) + dsun * ((y0 - yw) / dsun.y)
        cap = [f for f in bm.faces if len(f.verts) >= 20 and ((mw @ f.calc_center_median()) - c0).length < 0.5]
        bmesh.ops.delete(bm, geom=cap, context='FACES'); bm.to_mesh(hs.data); bm.free()
    bpy.ops.mesh.primitive_torus_add(major_radius=r + 0.05, minor_radius=0.06, location=(x, yw - 0.02, z), rotation=(math.pi / 2, 0, 0))
    t = bpy.context.object; t.data.materials.append(M['rib']); keep(t)
    for f in t.data.polygons: f.use_smooth = True
    bpy.ops.mesh.primitive_cylinder_add(radius=r + 0.01, depth=0.12, vertices=28, location=(x, yw + 0.05, z), rotation=(math.pi / 2, 0, 0))
    tb = bpy.context.object; tb.data.materials.append(M['dark']); keep(tb)       # short frame depth (the light well behind stays open)
    bpy.ops.mesh.primitive_cylinder_add(radius=r - 0.005, depth=0.2, vertices=28, location=(x, yw + 0.05, z), rotation=(math.pi / 2, 0, 0))
    cc = bpy.context.object; cc.hide_render = True; boolean(tb, cc); apply_mods(tb); bpy.data.objects.remove(cc, do_unlink=True)
    bpy.ops.mesh.primitive_cylinder_add(radius=r, depth=0.02, vertices=28, location=(x, yw + 0.04, z), rotation=(math.pi / 2, 0, 0))
    g = bpy.context.object; g.data.materials.append(M['glass']); keep(g)
    for k in range(6):
        a = k * math.pi / 3 + math.pi / 6
        keep(box(f"{name}_bolt{k}", (x + math.cos(a) * (r + 0.05), yw - 0.08, z + math.sin(a) * (r + 0.05)), (0.04, 0.03, 0.04), M['pipeS'], 0.0))
    PORTS.append(Vector((x, yw, z)))
PORTS = []

def fwd_screen(m):
    """ship status screen on the forward bulkhead (watch rota, meals, ship state)."""
    z = 1.5; y = .2
    P3.rr_panel(m, .7, .42, 0, z, m['frame_dk'], .04, .04, y=y)
    P3.box(.6, .01, .32, (0, y - .045, z), m['scr_g'], bevel=0)
    for i, w in enumerate((.42, .3, .5, .22)): P3.box(w, .004, .025, (-.28 + w / 2, y - .052, z + .1 - i * .06), m['scr_a'] if i == 0 else m['lamp'], bevel=0)

def fwd_bulkhead(x, hatch_y, opening_w=1.9):
    """forward bulkhead (seen face on): profile follows the far-wall lean and the mirrored near lean; flat crown."""
    far_pts = [(YF - d, z) for d, z in P3.PROF]
    pts = [(YN, 0.0)] + [(y, z) for y, z in far_pts] + [(YN, CEIL)]
    bm = bmesh.new(); t = 0.3
    a = [bm.verts.new((x - t / 2, y, F2 + z)) for y, z in pts]; b = [bm.verts.new((x + t / 2, y, F2 + z)) for y, z in pts]
    n = len(pts)
    for i in range(n):
        j = (i + 1) % n; bm.faces.new((a[i], a[j], b[j], b[i]))
    bm.faces.new(list(reversed(a))); bm.faces.new(b); bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    o = _obj("fwdbh", bm, KM['panel']); keep(o)
    c = cutter("fwdbh_op", x - 1, x + 1, hatch_y - opening_w / 2, hatch_y + opening_w / 2, F2 - 0.1, F2 + 2.7)
    boolean(o, c); apply_mods(o); bpy.data.objects.remove(c, do_unlink=True)
    keep(box("fwdbh_cap", (x, (YN + YF - 1.0) / 2, F2 + CEIL + 0.015), (0.32, YF - YN - 1.0, 0.03), M['sect'], 0.0))


# ---------------- round 3: one ship wall everywhere, a spaceship pressure hatch, nothing on the floor to trip over
P3.foot_loops = lambda *a, **k: None      # 0 g = EVA pack (Grigor 2026-12-11): no foot loops or grab bars on the floor

def lining(name, axis, face, sgn, a0, a1, zt, frames=(), gaps=(), trims=((0.9, None), (2.02, None))):
    """the far wall's lining applied to a flat wall face: olive lower band, panel seams, dark trims at the far wall's band
    heights, gunmetal I-beam frames. axis 'x' = face normal along x at x=face (span along y), 'y' = normal along y.
    sgn = which way the face looks (-1 = toward -axis)."""
    def B(nm, u, z, du, dz, dn, off, mat):
        n = face + sgn * off
        c = (n, u, F2 + z) if axis == 'x' else (u, n, F2 + z)
        s = (dn, du, dz) if axis == 'x' else (du, dn, dz)
        keep(box(nm, c, s, mat, 0.004))
    segs = [(a0, a1)]
    for g0, g1 in gaps:
        segs = [p for a, b in segs for p in (((a, b),) if g1 <= a or g0 >= b else ((a, g0), (g1, b))) if p[1] - p[0] > 0.02]
    for i, (a, b) in enumerate(segs):
        B(f"{name}_ol{i}", (a + b) / 2, min(0.9, zt) / 2, b - a, min(0.9, zt), 0.02, 0.01, KM['olive'])
        for k, (z, lim) in enumerate(trims):
            bb = min(b, lim) if lim is not None else b
            if z < zt - 0.02 and bb - a > 0.05: B(f"{name}_tr{i}{k}", (a + bb) / 2, z, bb - a, 0.035, 0.035, 0.018, KM['frame_dk'])
        # vertical panel seams every ~0.75 m between the trims (thin dark grooves)
        n = int((b - a) / 0.75)
        for k in range(1, n + 1):
            u = a + k * (b - a) / (n + 1)
            if all(abs(u - f) > 0.2 for f in frames):
                B(f"{name}_sm{i}{k}", u, (0.9 + min(2.02, zt)) / 2, 0.012, min(2.02, zt) - 0.9, 0.006, 0.004, KM['frame_dk'])
    for j, u in enumerate(frames):
        B(f"{name}_fw{j}", u, zt / 2, 0.03, zt, 0.12, 0.06, KM['frame'])        # web
        B(f"{name}_ff{j}", u, zt / 2, 0.13, zt, 0.025, 0.125, KM['frame'])      # flange toward the room
        for z in (0.25, 0.6, 1.05, 1.5, 1.95):
            if z < zt - 0.1:
                for s in (-1, 1): B(f"{name}_fr{j}{z}{s}", u + s * 0.045, z, 0.018, 0.018, 0.012, 0.14, KM['steel'])

def ship_hatch(m):
    """section pressure hatch (spaceship, not a ground door): thick gunmetal pressure collar with a bolt ring set into the
    bulkhead, recessed rounded leaf with a handwheel, six dogs, viewport, heavy hinges, status lamp.
    The collar's base is the raised sill; nothing stands on the floor in front of it."""
    BW, BH, OW, OH, SILL = 1.9, 2.45, .9, 2.0, .2
    zc = SILL + OH / 2
    bulk = P3.box(BW, .3, BH, (0, 0, BH / 2), m['panel'], bevel=.004)
    band = P3.box(BW, .32, .9, (0, 0, .45), m['olive'], bevel=.004)
    for o in (bulk, band): P3.cut(o, P3.poly_prism(P3.rr(OW + .02, OH + .02, .32), .8, None, (0, 0, zc), bevel=0))
    col = P3.poly_prism(P3.rr(1.44, 2.36, .55), .16, m['frame'], (0, -.23, 1.18), bevel=.014)
    P3.cut(col, P3.poly_prism(P3.rr(OW + .06, OH + .06, .34), .5, None, (0, -.23, zc), bevel=0))
    stp = P3.poly_prism(P3.rr(1.16, 2.2, .44), .05, m['frame_dk'], (0, -.33, 1.18), bevel=.008)
    P3.cut(stp, P3.poly_prism(P3.rr(OW + .06, OH + .06, .34), .5, None, (0, -.33, zc), bevel=0))
    # bolt ring on the collar face
    for x in (-.64, .64):
        for k in range(8): P3.cyl(.022, .02, (x, -.315, .3 + k * .26), m['steel'], (90, 0, 0), 8, 0)
    for k in range(5): P3.cyl(.022, .02, (-.36 + k * .18, -.315, 2.26), m['steel'], (90, 0, 0), 8, 0)
    # leaf, recessed in the collar
    leaf = P3.poly_prism(P3.rr(OW + .04, OH + .04, .33), .1, m['bluegrey'], (0, -.12, zc), bevel=.012)
    P3.poly_prism(P3.rr(OW - .16, OH - .2, .26), .03, m['frame_dk'], (0, -.18, zc), bevel=.008)       # stiffener plate
    for z in (zc - .55, zc + .25): P3.box(OW - .2, .035, .05, (0, -.2, z), m['frame'], bevel=.006)
    P3.torus(.12, .025, (0, -.2, zc + .62), m['frame'], (90, 0, 0)); P3.cyl(.11, .02, (0, -.19, zc + .62), m['glass'], (90, 0, 0), 24, 0)
    P3.torus(.2, .022, (0, -.27, zc - .12), m['steel'], (90, 0, 0))                                    # handwheel
    for a in (0, 45, 90, 135): P3.box(.4, .016, .022, (0, -.265, zc - .12), m['steel'], (0, a, 0), bevel=.003)
    P3.cyl(.05, .1, (0, -.23, zc - .12), m['frame_dk'], (90, 0, 0), 12)
    for s in (-1, 1):                                                                                  # dogs on both edges
        for z in (zc - .7, zc - .05, zc + .6):
            P3.cyl(.03, .05, (s * .4, -.2, z), m['frame_dk'], (90, 0, 0), 10)
            P3.box(.16, .03, .035, (s * .35, -.23, z + .02), m['steel'], (0, s * 15, 0), bevel=.005)
    for z in (zc - .62, zc + .62): P3.box(.14, .2, .26, (.56, -.34, z), m['frame_dk'], bevel=.012)    # hinges
    # status lamp on the collar head + door control beside it
    P3.box(.3, .05, .07, (0, -.33, 2.3), m['frame_dk'], bevel=.008); P3.box(.22, .01, .035, (0, -.36, 2.3), m['scr_g'], bevel=0)
    P3.box(.18, .06, .28, (.86, -.18, 1.35), m['frame_dk'], bevel=.01); P3.box(.13, .01, .12, (.86, -.215, 1.4), m['scr_g'], bevel=0)
    P3.cyl(.03, .02, (.86, -.22, 1.27), m['scr_a'], (90, 0, 0), 10, 0)
    # conduit round the collar (power + data to the door motor)
    return dict(desc='Section pressure hatch (ship)')

def end_section(name, x, z0):
    """dark section face where the hull is cut beyond a waist-cut end wall: fills from the far-wall lining back to the hull,
    so nothing beyond the room shows through at the top corner."""
    pts = [(YF - P3.wd(z) - 0.02 - 0.33, z) for z in [z0] + [zz for d, zz in P3.PROF if zz > z0]]
    pts = pts + [(7.2, CEIL + 0.12), (7.2, z0)]
    bm = bmesh.new(); vs = [bm.verts.new((x, y, F2 + z)) for y, z in pts]; bm.faces.new(vs)
    o = _obj(name, bm, M['sect']); sd = o.modifiers.new("s", 'SOLIDIFY'); sd.thickness = 0.03; keep(o)

def mess_table(m):
    """crew table for 8: rounded top on two pedestals in floor tracks, swivel seats with lap straps (0 g)."""
    Z = .76
    top = P3.poly_prism(P3.rr(2.6, 1.0, .32), .045, m['steel'], (0, 0, 0), bevel=.01)
    top.rotation_euler = (math.radians(90), 0, 0); top.location = (0, 0, Z)
    ed = P3.poly_prism(P3.rr(2.66, 1.06, .34), .03, m['frame_dk'], (0, 0, 0), bevel=.004)
    ed.rotation_euler = (math.radians(90), 0, 0); ed.location = (0, 0, Z - .035)
    for s in (-1, 1): P3.box(2.0, .03, .03, (0, s * .44, Z + .035), m['frame_dk'], bevel=.004)       # clamp rails
    for x in (-.85, 0, .85):
        for s in (-1, 1): P3.torus(.045, .008, (x + .25, s * .3, Z + .024), m['frame_dk'], None, 20, 6)  # mag cup wells
    for x in (-.8, .8):
        P3.cyl(.07, Z - .04, (x, 0, (Z - .04) / 2), m['frame'], None, 16)
        P3.cyl(.2, .03, (x, 0, .015), m['frame_dk'], None, 20)
    for s in (-1, 1): P3.box(3.6, .09, .006, (0, s * .85, .003), m['frame_dk'], bevel=.001)             # seat tracks, flush
    P3.box(.09, 1.6, .006, (-1.6, 0, .003), m['frame_dk'], bevel=.001); P3.box(.09, 1.6, .006, (1.6, 0, .003), m['frame_dk'], bevel=.001)
    seats = [(x, s * .85, 0 if s > 0 else 180) for x in (-.85, 0, .85) for s in (-1, 1)] + [(-1.62, 0, 90), (1.62, 0, -90)]
    for i, (x, y, rz) in enumerate(seats):
        r = math.radians(rz); dx, dy = -math.sin(r), math.cos(r)       # (dx, dy) points away from the table
        P3.cyl(.045, .42, (x, y, .21), m['frame'], None, 12)
        P3.box(.2, .2, .03, (x, y, .015), m['frame_dk'], bevel=.004)
        P3.box(.44, .42, .07, (x, y, .46), m['leather'], (0, 0, rz), bevel=.025, seg=3)
        P3.box(.42, .06, .44, (x + dx * .22, y + dy * .22, .76), m['leather'], (0, 0, rz), bevel=.025, seg=3)
        P3.box(.06, .3, .012, (x, y, .5), m['canvas'], (0, 0, rz), bevel=.002)                         # lap strap
    # what's on the table: mugs in their wells, ration packs, a flask, a tablet in a clip
    P2m.mug(m, -.6, .3, Z + .02, m['c2']); P2m.mug(m, .25, -.3, Z + .02); P2m.mug(m, 1.1, .3, Z + .02, m['c1'])
    P2m.ration(m, -.2, .25, Z + .02, 12); P2m.ration(m, .55, -.2, Z + .02, -18); P2m.ration(m, -.95, -.25, Z + .02, 5)
    P3.box(.16, .1, .2, (.1, .15, Z + .12), m['steel'], bevel=.02); P3.cyl(.02, .04, (.1, .15, Z + .24), m['dark'], None, 10)
    P3.box(.26, .18, .015, (-.3, -.15, Z + .03), m['dark'], (0, 0, 8), bevel=.004)
    P3.box(.22, .14, .004, (-.3, -.15, Z + .04), m['scr_g'], (0, 0, 8), bevel=0)

def access_panel(m):
    """removable maintenance panel in the lower band (quarter-turn latches)."""
    y = P3.wy(.55)
    P3.rr_panel(m, .62, .5, 0, .55, m['olive'], .025, .05, y=y)
    P3.rr_panel(m, .54, .42, 0, .55, m['bluegrey'], .01, .04, y=y - .02)
    for dx in (-.24, .24):
        for dz in (-.18, .18): P3.cyl(.018, .012, (dx, y - .03, .55 + dz), m['steel'], (90, 0, 0), 10, .002)
    P3.box(.12, .012, .03, (0, y - .035, .73), m['dark'], bevel=.003)
    P3.box(.06, .02, .04, (.25, y - .03, .87), m['scr_a'], bevel=.004)

def crew_board(m):
    """lived-in bay: crew patch, pinned photos + notes under clips, sealed herb box on latches."""
    z = 1.35; y = P3.wy(z)
    P3.rr_panel(m, .9, .55, 0, z, m['frame_dk'], .02, .04, y=y)
    P3.rr_panel(m, .84, .49, 0, z, m['cork'] if 'cork' in m else m['ochre'], .01, .03, y=y - .015)
    for i, (dx, dz, c, rz) in enumerate(((-.28, .1, m['cream'], 4), (-.12, -.08, m['white'], -6), (.05, .12, m['cream'], 2),
                                          (.2, -.05, m['white'], 8), (.31, .13, m['cream'], -3))):
        P3.box(.14, .005, .1, (dx, y - .027, z + dz), c, (0, rz, 0), bevel=0)
        P3.box(.03, .006, .02, (dx, y - .03, z + dz + .05), m['steel'], bevel=0)
    P3.cyl(.07, .015, (-.36, y - .03, z - .17), m['c3'], (90, 0, 0), 24, .003)                   # crew patch roundel
    P3.cyl(.05, .017, (-.36, y - .031, z - .17), m['olive'], (90, 0, 0), 24, 0)
    # herb box: sealed tray with a clear lid, latched to the wall
    yb = P3.wy(.95)
    P3.box(.6, .22, .16, (0, yb - .12, .95), m['bluegrey'], bevel=.02)
    for k in range(5): P3.sph(.07, (-.22 + k * .11, yb - .12, 1.06), m['c4'], 1, 1, .6, 10)
    P3.box(.6, .22, .02, (0, yb - .12, 1.13), m['glass'], bevel=.01)
    for x in (-.31, .31): P3.box(.04, .06, .12, (x, yb - .03, .95), m['frame_dk'], bevel=.005)

def stores_rack(m):
    """low galley stores along the aft wall (kept under the waist cut): latched bins, a water tank with a tap, strapped packs."""
    L, D, H = 3.0, .6, .9
    P3.box(L, D, .06, (0, 0, .03), m['frame_dk'], bevel=.006)
    P3.box(L, D, .04, (0, 0, H), m['steel'], bevel=.008)
    for x in (-L / 2 + .03, -.5, .5, L / 2 - .03): P3.box(.05, D, H, (x, 0, H / 2), m['frame'], bevel=.004)
    for i, x in enumerate((-1.0, 0.0)):
        for j, z in enumerate((.27, .63)):
            P3.rr_panel(m, .9, .3, x, z, m['bluegrey'] if (i + j) % 2 else m['olive'], .02, .04, y=-D / 2 + .01)
            P3.box(.16, .012, .03, (x, -D / 2 - .012, z + .08), m['dark'], bevel=.003)
            P3.cyl(.016, .012, (x + .36, -D / 2 - .012, z), m['steel'], (90, 0, 0), 10, .002)
    # water tank + tap in the last bay
    P3.cyl(.24, .7, (1.0, .02, .45), m['white'], None, 24, .01)
    for z in (.15, .75): P3.torus(.245, .012, (1.0, .02, z), m['frame_dk'], None, 24, 6)
    P3.box(.06, .1, .05, (1.0, -.26, .62), m['steel'], bevel=.006); P3.box(.08, .03, .14, (1.0, -.3, .55), m['c2'], bevel=.004)
    P3.box(.16, .005, .08, (1.0, -.255, .4), m['scr_g'], bevel=0)
    # ration packs strapped on top, ready for the galley magazine
    for k, x in enumerate((-1.2, -1.0, -.8, -.55)): P2m.ration(m, x, -.05 + (k % 2) * .12, H + .02, 6 * k)
    P3.box(1.0, .05, .015, (-.9, .0, H + .07), m['canvas'], bevel=.002)
    P3.grab_rail((-1.4, -D / 2 - .01, .8), (.6, -D / 2 - .01, .8), m['steel'], .04)
    # a helmet clipped on top + a duffel strapped down: someone came off watch and dropped their kit here
    P3.sph(.17, (.35, 0, H + .17), m['white'], 1, 1, .95, 20); P3.box(.22, .02, .1, (.35, -.16, H + .17), m['glass'], bevel=.02)
    P3.cyl(.17, .55, (-.05, .05, H + .17), m['olive'], (0, 90, 0), 16, .02)
    for x in (-.2, .1): P3.box(.04, .38, .36, (x, .05, H + .17), m['canvas'], bevel=.004)
    foot = P3.tube; foot([(-.4, -D / 2 - .25, 0), (-.4, -D / 2 - .25, .06), (.0, -D / 2 - .25, .06), (.0, -D / 2 - .25, 0)], .012, m['steel'], 0)

def load_person(which, x, y, rotz, kit_layers=False):
    """append the real captain body (captain-bodies man.blend / woman.blend: rigged, layered, 'easy strength' pose).
    Indoors: coverall + jacket, no harness kit. The body faces -y in its file."""
    path = os.path.join(RUG, which + ".blend")
    with bpy.data.libraries.load(path, link=False) as (src, dst):
        dst.objects = [n for n in src.objects if n.startswith(which)]
    T = Matrix.Translation((x, y, F2)) @ Matrix.Rotation(math.radians(rotz), 4, 'Z')
    harness = ('_belt', '_buckle', '_pouch', '_flap', '_strap', '_legloop', '_drop', '_chest', '_armtab')
    for o in dst.objects:
        sc.collection.objects.link(o)
        if o.name.endswith(('_briefs', '_tank', '_undersuit')) or (not kit_layers and any(h in o.name for h in harness)): o.hide_render = True
        for md in o.modifiers:
            if md.name == 'DressMask': md.show_render = True
        for ms in o.material_slots:
            if ms.material: paint_look.SKIP.add(ms.material.name)
    for o in dst.objects:
        if o.parent is None: o.matrix_world = T @ o.matrix_world
    return dst.objects

def wall_screen(m):
    """ship status screen on the far wall (watch rota, meals, ship state)."""
    z = 1.33; y = P3.wy(z)
    P3.rr_panel(m, .7, .42, 0, z, m['frame_dk'], .04, .04, y=y)
    P3.box(.6, .01, .32, (0, y - .045, z), m['scr_g'], bevel=0)
    for i, w in enumerate((.42, .3, .5, .22)): P3.box(w, .004, .025, (-.28 + w / 2, y - .052, z + .1 - i * .06), m['scr_a'] if i == 0 else m['lamp'], bevel=0)

def loose_life(m):
    """lived-in bits, all strapped or clipped for 0 g: jacket over a seat back, a duffel clipped by the stores, a helmet on a hook."""
    pass

def build_galley():

    x0, x1, lin = RX0 - 0.3, RX1 + 0.3, 0.32
    # real hull around the room: skin + hull ribs, roof off above the crown, near side cut at the waist,
    # sliced 0.6 m under the deck (the hold below is not part of this picture)
    xs = sorted(set([x0, x1] + [x for x, _ in a2.ALL_SECS if x0 < x < x1]))
    bm = bmesh.new(); annulus(bm, xs, lambda x: offset_ring(ring_at(x), lin), ring_at)
    sk = _obj("skin", bm, M['skin']); skin_mats(sk, lin); dollhouse(sk, x0, x1, F2, F2 + CEIL + 0.1, below=F2 - 0.6)
    bm = bmesh.new()
    for x in [x0 + 0.15] + RIBS + [x1 - 0.15]:
        r0 = offset_ring(ring_at(x), lin - 0.02); r1 = offset_ring(ring_at(x), lin + 0.24)
        annulus(bm, [x - 0.12, x + 0.12], lambda _x, r=r1: r, lambda _x, r=r0: r)
    rb = _obj("ribs", bm, M['rib']); dollhouse(rb, x0, x1, F2, F2 + CEIL + 0.1, below=F2 + 0.01)
    # neighbours (corridor, side bays) are cut at the waist like any near wall, so the room reads on its own.
    # Light blockers stand only where things were cut away, never on top of what is drawn.
    for nm in ("skin", "ribs"):
        g = GHOSTS.pop(nm); bpy.data.objects.remove(g, do_unlink=True)
    hw = w_hull = max(abs(p[0]) for p in ring_at(-7.0)) + 0.2
    ghost_box("top_ghost", ((x0 + x1) / 2, 0, F2 + CEIL + 0.05), (x1 - x0 + 0.4, 2 * hw, 0.1))
    for s_ in (-1,): ghost_box(f"side_ghost{s_}", ((x0 + x1) / 2, s_ * hw, F2 + (1.2 + CEIL) / 2 + 0.01), (x1 - x0 + 0.4, 0.1, CEIL - 1.2))
    for xx in (x0 - 0.1, x1 + 0.1): ghost_box(f"end_ghost{xx}", (xx, 0, F2 + (1.2 + CEIL) / 2 + 0.01), (0.1, 2 * hw, CEIL - 1.2))
    # deck across the whole hull width; the room's near lane is open grating over the runs
    dk, w = deck("deck", x0, x1, F2, lin, hole=(RX0, RX1, YN, -0.8)); keep(dk)
    keep(box("deck_under", ((x0 + x1) / 2, 0, F2 - 0.45), (x1 - x0, 2 * w, 0.3), M['sect'], 0.0))
    keep(box("void", ((RX0 + RX1) / 2, (YN - 0.8) / 2, F2 - 0.34), (RX1 - RX0, -0.8 - YN, 0.04), M['dark'], 0.0))
    for x in (-11.25, -9.75, -8.25, -6.75, -5.25, -3.75, -2.75):
        kit_place(P1m.p_grating, x, -1.55, 0, F2 - 0.32)
    # walls: far = kit curved lining (with ribs); fwd bulkhead seen face on; aft + corridor walls cut at the waist
    far_wall()
    fwd_bulkhead(RX1, 0.95)
    low_wall("aftw", RX0 - 0.15, RX0 + 0.15, YN, YF - 0.05)
    low_wall("corrw", RX0, RX1, YN - 0.15, YN, gaps=((-3.3, 1.0),))
    keep(box("corr_sill", (-3.3, YN - 0.07, F2 + 0.1), (1.0, 0.3, 0.2), M['rib'], 0.01))
    low_wall("corrw2", RX0 - 0.3, RX1 + 0.3, -3.55, -3.4, h=1.2)          # corridor outer wall (side bay behind)
    for x in (-11.4, -8.4, -5.4):
        grab_rail(f"corrgrab{x}", (x, -3.38, F2 + 1.0), (x + 2.2, -3.38, F2 + 1.0), 'y', -0.07)
    # far wall bays: two galley modules aft, access panel, the fold-down mess pair, crew board; light bars on ribs
    far(P3.p_b_galley)(BAYS[0]); far(P3.p_b_galley)(BAYS[1])
    far(access_panel)(BAYS[2])
    for o in far(P3.p_b_messtable)(RIBS[3] + 0.75):   # 3 m wide, centred on the mid rib; drop its floor foot bar
        if o.type in ('MESH', 'CURVE') and max((o.matrix_world @ Vector(c)).z for c in o.bound_box) < F2 + 0.2:
            PROPS.remove(o) if o in PROPS else None; bpy.data.objects.remove(o, do_unlink=True)
    far(crew_board)(BAYS[5])
    far(P3.p_b_walllamp)(RIBS[5] + 0.75)
    # forward bulkhead: pressure hatch to the med bay, the standard room panel by the corridor door, fire station
    kit_place(ship_hatch, RX1, 0.95, -90)
    for fn, yy in ((P1m.p_roompanel, -1.45), (P1m.p_fire, 2.75)):   # just the panel / cabinet, set into the ship wall
        new = kit_place(fn, RX1 - 0.38, yy, -90)
        for o in [o for o in new if o.type == 'MESH' and o.active_material in (KM['panel'], KM['olive'])]:
            PROPS.remove(o) if o in PROPS else None; bpy.data.objects.remove(o, do_unlink=True)
    # the far wall's lining on every wall: forward bulkhead (seen face on), aft wall + corridor walls (cut at the waist)
    lining("fwdL", 'x', RX1 - 0.15, -1, YN + 0.15, YF - 0.05, CEIL, frames=(-0.62, 2.2, 3.37, 4.55),
           gaps=((-0.05, 1.95),), trims=((0.9, None), (2.02, YF - 0.25)))
    lining("aftL", 'x', RX0 - 0.15, -1, YN, YF - 0.05, 1.2, frames=(-0.75, 0.75, 2.25, 3.75, 5.25))
    lining("corrL", 'y', YN - 0.15, -1, RX0, RX1, 1.2, frames=RIBS[:-1], gaps=((-3.8, -2.8),))
    lining("corr2L", 'y', -3.55, -1, RX0 - 0.3, RX1 + 0.3, 1.2, frames=RIBS[:-1])
    end_section("aftEnd", RX0 + 0.13, 1.2)
    kit_place(fwd_screen, RX1 - 0.38, 3.95, -90)
    kit_place(P1m.p_locker, RX1 - 0.47, 5.25, -90)                 # galley stores locker in the far corner
    # corners: chamfered corner panels where the far wall meets each bulkhead, posts where the walls meet the corridor wall
    corner_chamfer("cornerF", RX1 - 0.15, -1); corner_chamfer("cornerA", RX0 + 0.15, 1)
    corner_post("postFN", RX1 - 0.3, YN - 0.0, CEIL); corner_post("postAN", RX0, YN - 0.07, 1.2, 0.4)
    # two portholes over the fold-down mess: daylight by day, moonlight at night
    porthole("phA", -7.66, F2 + 1.3); porthole("phB", -4.34, F2 + 1.3)   # either side of the mess, clear of its arm
    # cut ceiling: section slab from the crown back to the hull, so the space above the leaning wall isn't an open void
    keep(box("crowncut", ((RX0 + RX1) / 2, (YF - 1.0 + 6.95) / 2, F2 + CEIL - 0.05), (RX1 - RX0 + 0.3, 6.95 - YF + 1.0, 0.1), M['sect'], 0.0))
    # low stores rack along the aft wall (stays under the waist cut)
    kit_place(stores_rack, RX0 + 0.5, 0.9, 90)
    # crew table in the middle of the room, on the solid deck
    kit_place(mess_table, -7.0, 1.7)
    return ((RX0 + RX1) / 2 + 0.2, 2.1, F2 + 0.7), 14.2

# ================================================================== MED BAY (upper deck, x 0.8 .. 4.0; blueprint v2 'med')
# Same ship as the galley: far-wall lining with hull frames, lined bulkheads, pressure hatch, porthole, hidden lights,
# nothing on the floor. Treatment bed on the far wall under a porthole, medical stores + sink on the forward bulkhead.
def med_sink(m):
    """wall sink: rounded steel basin in a white shroud, sensor tap, splash panel, towel clip (0 g: water by suction)."""
    z = .9
    P3.poly_prism(P3.rr(.62, .5, .08), .3, m['white'], (0, -.03, z - .1), bevel=.012)            # shroud
    P3.box(.5, .26, .04, (0, -.12, z + .13), m['steel'], bevel=.01)
    P3.cyl(.16, .06, (0, -.14, z + .13), m['frame_dk'], None, 24, .004)                           # basin
    P3.box(.06, .06, .14, (0, .04, z + .25), m['steel'], bevel=.01); P3.box(.05, .1, .03, (0, -.02, z + .32), m['steel'], bevel=.008)
    P3.box(.6, .02, .5, (0, .11, z + .48), m['white'], bevel=.006)                                 # splash panel
    P3.box(.16, .04, .22, (.2, .08, z + .55), m['frame_dk'], bevel=.01); P3.box(.1, .01, .05, (.2, .055, z + .6), m['scr_g'], bevel=0)
    P3.box(.22, .03, .3, (-.4, .09, z + .18), m['canvas'], bevel=.01)                              # towel under a clip
    P3.box(.24, .02, .03, (-.4, .07, z + .34), m['steel'], bevel=.004)
    return {}

def stretcher(m):
    """folded rescue stretcher strapped flat to the wall, for 0 g casualty moves (survival: carry / drag / stretcher)."""
    P3.box(.5, .08, 1.0, (0, .1, .65), m['ochre'], bevel=.02)
    for z in (.3, 1.0): P3.box(.56, .1, .05, (0, .09, z), m['canvas'], bevel=.006)
    P3.box(.04, .1, 1.05, (-.22, .08, .65), m['frame_dk'], bevel=.006); P3.box(.04, .1, 1.05, (.22, .08, .65), m['frame_dk'], bevel=.006)
    return {}

def build_medbay():
    global RX0, RX1, RIBS, BAYS, ROOMLIGHT, PEOPLE_D, PEOPLE_N
    RX0, RX1 = 0.8, 4.0
    RIBS = [1.3, 3.5]; BAYS = [2.4]
    x0, x1, lin = RX0 - 0.3, RX1 + 0.3, 0.32
    xs = sorted(set([x0, x1] + [x for x, _ in a2.ALL_SECS if x0 < x < x1]))
    bm = bmesh.new(); annulus(bm, xs, lambda x: offset_ring(ring_at(x), lin), ring_at)
    sk = _obj("skin", bm, M['skin']); skin_mats(sk, lin); dollhouse(sk, x0, x1, F2, F2 + CEIL + 0.1, below=F2 - 0.6)
    bm = bmesh.new()
    for x in [x0 + 0.15] + RIBS + [x1 - 0.15]:
        r0 = offset_ring(ring_at(x), lin - 0.02); r1 = offset_ring(ring_at(x), lin + 0.24)
        annulus(bm, [x - 0.12, x + 0.12], lambda _x, r=r1: r, lambda _x, r=r0: r)
    rb = _obj("ribs", bm, M['rib']); dollhouse(rb, x0, x1, F2, F2 + CEIL + 0.1, below=F2 + 0.01)
    for nm in ("skin", "ribs"):
        g = GHOSTS.pop(nm); bpy.data.objects.remove(g, do_unlink=True)
    hw = max(abs(p[0]) for p in ring_at(2.4)) + 0.2
    ghost_box("top_ghost", ((x0 + x1) / 2, 0, F2 + CEIL + 0.05), (x1 - x0 + 0.4, 2 * hw, 0.1))
    ghost_box("side_ghost-1", ((x0 + x1) / 2, -hw, F2 + (1.2 + CEIL) / 2 + 0.01), (x1 - x0 + 0.4, 0.1, CEIL - 1.2))
    for xx in (x0 - 0.1, x1 + 0.1): ghost_box(f"end_ghost{xx}", (xx, 0, F2 + (1.2 + CEIL) / 2 + 0.01), (0.1, 2 * hw, CEIL - 1.2))
    dk, w = deck("deck", x0, x1, F2, lin, hole=(RX0, RX1, YN, -0.8)); keep(dk)
    keep(box("deck_under", ((x0 + x1) / 2, 0, F2 - 0.45), (x1 - x0, 2 * w, 0.3), M['sect'], 0.0))
    keep(box("void", ((RX0 + RX1) / 2, (YN - 0.8) / 2, F2 - 0.34), (RX1 - RX0, -0.8 - YN, 0.04), M['dark'], 0.0))
    for x in (1.55, 3.05): kit_place(P1m.p_grating, x, -1.55, 0, F2 - 0.32)
    # walls: same lining everywhere
    far_wall()
    fwd_bulkhead(RX1, 0.95)
    low_wall("aftw", RX0 - 0.15, RX0 + 0.15, YN, YF - 0.05)
    low_wall("corrw", RX0, RX1, YN - 0.15, YN, gaps=((1.6, 1.0),))
    keep(box("corr_sill", (1.6, YN - 0.07, F2 + 0.1), (1.0, 0.3, 0.2), M['rib'], 0.01))
    low_wall("corrw2", RX0 - 0.3, RX1 + 0.3, -3.55, -3.4, h=1.2)
    grab_rail("corrgrab", (2.4, -3.38, F2 + 1.0), (4.1, -3.38, F2 + 1.0), 'y', -0.07)
    # treatment bed on the far wall (kit med bed without its flat wall slab), porthole over the bed, light on the patient
    new = kit_place(P2m.p_medbed, 2.4, YF - 0.27)
    for o in [o for o in new if o.type == 'MESH' and (o.active_material in (KM['panel'], KM['olive'])
              or (o.active_material == KM['frame'] and o.dimensions.z > 2.2))]:
        PROPS.remove(o) if o in PROPS else None; bpy.data.objects.remove(o, do_unlink=True)
    porthole("phM", 2.4, F2 + 1.25, r=0.24)
    # forward bulkhead: hatch to crew quarters, room panel, fire station, medical stores (glass-front), wall sink
    kit_place(ship_hatch, RX1, 0.95, -90)
    for fn, yy in ((P1m.p_roompanel, -1.45), (P1m.p_fire, 2.6), (P2m.p_medlocker, 4.0)):
        new = kit_place(fn, RX1 - 0.38 if fn is not P2m.p_medlocker else RX1 - 0.36, yy, -90)
        for o in [o for o in new if o.type == 'MESH' and (o.active_material in (KM['panel'], KM['olive'])
                  or (o.active_material == KM['frame'] and o.dimensions.z > 2.2))]:
            PROPS.remove(o) if o in PROPS else None; bpy.data.objects.remove(o, do_unlink=True)
    kit_place(med_sink, RX1 - 0.3, 5.25, -90)
    lining("fwdL", 'x', RX1 - 0.15, -1, YN + 0.15, YF - 0.05, CEIL, frames=(-0.62, 2.0, 3.3, 4.7),
           gaps=((-0.05, 1.95),), trims=((0.9, None), (2.02, YF - 0.25)))
    lining("aftL", 'x', RX0 - 0.15, -1, YN, YF - 0.05, 1.2, frames=(-0.75, 0.75, 2.25, 3.75, 5.25))
    lining("corrL", 'y', YN - 0.15, -1, RX0, RX1, 1.2, frames=RIBS, gaps=((1.1, 2.1),))
    lining("corr2L", 'y', -3.55, -1, RX0 - 0.3, RX1 + 0.3, 1.2, frames=RIBS)
    end_section("aftEnd", RX0 + 0.13, 1.2)
    corner_chamfer("cornerF", RX1 - 0.15, -1); corner_chamfer("cornerA", RX0 + 0.15, 1)
    corner_post("postFN", RX1 - 0.3, YN, CEIL); corner_post("postAN", RX0, YN - 0.07, 1.2, 0.4)
    keep(box("crowncut", ((RX0 + RX1) / 2, (YF - 1.0 + 6.95) / 2, F2 + CEIL - 0.05), (RX1 - RX0 + 0.3, 6.95 - YF + 1.0, 0.1), M['sect'], 0.0))
    # stretcher strapped to the aft wall (inside face), by the door
    kit_place(stretcher, RX0 + 0.22, 0.4, 90)
    ROOMLIGHT = dict(hid=(1.7, 3.1), nb=(1.0, 3.6),
                     keys=(("key", (RX0 + 0.4, -1.6), (2.8, 3.6), 520), ("key2", (RX1 - 0.4, -1.8), (3.6, 4.2), 260)),
                     pools=(("bedpool", (2.4, 5.3, F2 + CEIL - 0.1), 45, (1.0, 0.8, 0.6)),
                            ("lockerglow", (3.4, 4.0, F2 + 1.3), 12, (0.8, 0.9, 1.0))))
    PEOPLE_D = (("woman", 2.8, 4.6, -150), ("man", 1.45, 3.6, 160))      # medic at the bed, captain waiting
    PEOPLE_N = (("woman", 2.05, 4.9, 180),)                               # night: medic checking the bed
    return ((RX0 + RX1) / 2 + 0.3, 2.0, F2 + 0.7), 10.5

# ================================================================== build, light, shoot
RL = dict(hid=(-10.0, -7.0, -4.0), nb=(-10.5, -7.0, -3.5),
          keys=(("key", (-11.2, -1.6), (-6.5, 2.6), 900), ("key2", (-4.8, -1.8), (-3.0, 3.5), 450)),
          pools=(("tablepool", (-7.0, 1.25, F2 + CEIL - 0.1), 60, (1.0, 0.72, 0.45)), ("galleyglow", (-9.75, 3.7, F2 + 1.0), 25, (1.0, 0.75, 0.5))))
if ROOM == "medbay":
    tgt, osz = build_medbay(); RL.update(ROOMLIGHT)
else:
    tgt, osz = build_galley()
if ROOM == "medbay":
    for args in (PEOPLE_N if NIGHT else PEOPLE_D): load_person(*args)
if ROOM == "galley":
    # people for scale: day = captain at the galley + crew at the table; night = one crew on night watch with a mug
    if not NIGHT:
        load_person("man", -9.0, 4.95, 180)           # captain at the galley
        load_person("woman", -4.75, 0.9, -90)       # crew at the table end
    else:
        load_person("woman", -9.0, 4.95, 180)         # night watch, making a drink at the galley

for o in bpy.data.objects:
    if o.type in ('MESH', 'LIGHT', 'CURVE') and o not in GROUND and o.name != "sun" and o.parent is None: o.location.z += DZ
for g in GROUND: g.hide_render = True; g.hide_viewport = True

paint_look.apply(sc, sun, coll, 1600)
bg = world.node_tree.nodes["Background"]
# closed room: the uncut ghosts (hull, ceiling, near walls) keep the sun out. Only the ship's own lamps light it:
# panels in the cut-away ceiling + near wall (not drawn, still lighting), the far-wall light bars and the galley strips.
hid = []
for i, x in enumerate(RL['hid']):                       # cut-away ceiling panels: small, so shadows stay firm
    hid.append(((x, 1.6, F2 + CEIL - 0.05), (0.5, 0.2), 0))
nb = [((x, y, F2 + CEIL - 0.1), (1.2, 0.3), 2) for x in RL['nb'] for y in (-2.9, -5.3)]   # corridor + near side bay
if NIGHT:
    col, e_ceil = (1.0, 0.66, 0.38), 45                        # ship night: dim amber
    bg.inputs[0].default_value = (0.05, 0.07, 0.14, 1); bg.inputs[1].default_value = 0.35
    sun.data.color = (0.62, 0.72, 1.0); sun.data.energy = 0.6
else:
    col, e_ceil = (1.0, 0.90, 0.78), 95                       # ship day: warm white
    sun.data.energy = 4.0
for i, (p, sz, side) in enumerate(hid + nb):
    hl = bpy.data.lights.new(f"hid{i}", 'AREA'); hl.shape = 'RECTANGLE'; hl.size, hl.size_y = sz; hl.color = col
    hl.energy = e_ceil * (0.25 if side == 2 else 1.0)
    ho = bpy.data.objects.new(f"hid{i}", hl); sc.collection.objects.link(ho); ho.location = (p[0], p[1], p[2] + DZ)
# daylight / moonlight through the portholes: a tight spot in each light well, cool against the warm lamps
for i, pc in enumerate(PORTS):
    dsun = Vector((-0.53, 0.6, 0.6)).normalized()
    l = bpy.data.lights.new(f"port{i}", 'SPOT'); l.spot_size = math.radians(30); l.spot_blend = 0.2; l.shadow_soft_size = 0.02
    l.energy = 3500 if not NIGHT else 140; l.color = (1.0, 0.96, 0.88) if not NIGHT else (0.55, 0.68, 1.0)
    o = bpy.data.objects.new(f"port{i}", l); sc.collection.objects.link(o)
    o.location = pc + dsun * 1.4 + Vector((0, 0, DZ)); o.rotation_euler = (-dsun).to_track_quat('-Z', 'Y').to_euler()
    # sky glow round the window: soft fill just inside the glass, so the wall around a porthole brightens too
    f = bpy.data.lights.new(f"portfill{i}", 'AREA'); f.shape = 'DISK'; f.size = 0.5
    f.energy = 60 if not NIGHT else 8; f.color = (0.8, 0.88, 1.0) if not NIGHT else (0.5, 0.62, 1.0)
    fo = bpy.data.objects.new(f"portfill{i}", f); sc.collection.objects.link(fo)
    fo.location = pc + Vector((0, -0.12, DZ)); fo.rotation_euler = (math.radians(-90), 0, 0)
# key light: one cut-away ceiling spot over the near-aft corner, small, so people, chairs and props throw readable
# shadows across the floor toward the far walls (the same side the camera sees)
for nm, p, aim, e in [(n_, (p_[0], p_[1], F2 + CEIL - 0.05), (a_[0], a_[1], F2), e_) for n_, p_, a_, e_ in RL['keys']]:
    l = bpy.data.lights.new(nm, 'SPOT'); l.energy = e * (0.35 if NIGHT else 1.0); l.color = col; l.spot_size = math.radians(110)
    l.spot_blend = 0.6; l.shadow_soft_size = 0.06
    o = bpy.data.objects.new(nm, l); sc.collection.objects.link(o); o.location = (p[0], p[1], p[2] + DZ)
    o.rotation_euler = (Vector(aim) - Vector(p)).to_track_quat('-Z', 'Y').to_euler()
if NIGHT:
    # warm pool over the table (cut-away pendant) + the galley under-glow
    for nm, p, e, c in RL['pools']:
        l = bpy.data.lights.new(nm, 'AREA'); l.shape = 'DISK'; l.size = 0.8 if nm.endswith("glow") else 1.2; l.energy = e; l.color = c
        o = bpy.data.objects.new(nm, l); sc.collection.objects.link(o); o.location = (p[0], p[1], p[2] + DZ)
        if nm.endswith("glow"): o.rotation_euler = (math.radians(-80), 0, 0)
for m in bpy.data.materials:            # kit lamp lenses: a touch dimmer by day, brighter by night
    if m.name.startswith("lamp") and m.node_tree and "BSDF" in m.node_tree.nodes:
        m.node_tree.nodes["BSDF"].inputs["Emission Strength"].default_value = 14 if NIGHT else 6

BGC = (0.115, 0.105, 0.10) if not NIGHT else (0.07, 0.075, 0.09)

def _load(p):
    import numpy as np
    im = bpy.data.images.load(p); w, h = im.size
    a = np.empty(w * h * 4, np.float32); im.pixels.foreach_get(a); bpy.data.images.remove(im)
    return a.reshape(h, w, 4)[::-1]

def post_bpy(exr, png, r, lexr):
    """same paint pass as paint_look.post (Blender's own image IO), composited on a plain backdrop."""
    import numpy as np
    c = _load(exr); a = np.clip(c[..., 3:4], 0, 1)
    rgb = paint_look._srgb(c[..., :3] / np.maximum(a, 1e-4)) * a + np.array(BGC) * (1 - a)
    if r > 0: rgb = paint_look.kuwahara(rgb, r)
    lum = (rgb @ np.array([0.299, 0.587, 0.114]))[..., None]
    rgb = np.clip(lum + (rgb - lum) * 1.12, 0, 1); rgb = np.clip(0.5 + (rgb - 0.5) * 1.08, 0, 1)
    l = _load(lexr); fa = np.clip(l[..., 3:4], 0, 1); frgb = paint_look._srgb(l[..., :3] / np.maximum(fa, 1e-4))
    rgb = rgb * (1 - fa) + frgb * fa
    h, w, _ = rgb.shape; out = np.concatenate([rgb, np.ones((h, w, 1))], -1)[::-1].astype(np.float32).ravel()
    im = bpy.data.images.new("out", w, h, alpha=False); im.pixels.foreach_set(out)
    im.filepath_raw = png; im.file_format = 'PNG'; im.save()

HOLD = bpy.data.materials.new("holdout_all"); HOLD.use_nodes = True
_hn = HOLD.node_tree; [_hn.nodes.remove(n) for n in list(_hn.nodes) if n.type == 'BSDF_PRINCIPLED']
_hn.links.new(_hn.nodes.new("ShaderNodeHoldout").outputs[0], _hn.nodes["Material Output"].inputs[0])
rx, ry = (1000, 700) if FAST else (2400, 1680)
d = GC; t = Vector(tgt); t.z += DZ
zm = next((a for a in ARGS if a.startswith("zoom:")), None)
if zm: _, zx, zy, zz, zs = zm.split(":"); t = Vector((float(zx), float(zy), float(zz) + DZ)); osz = float(zs)
cam.location = t + d * 200; cd.ortho_scale = osz; cam.rotation_euler = (-d).to_track_quat('-Z', 'Y').to_euler()
sc.render.resolution_x, sc.render.resolution_y = rx, ry
sc.render.line_thickness = 0.5 + 0.45 * rx / 1000
sc.render.film_transparent = True
st = sc.render.image_settings
try: st.media_type = 'IMAGE'
except Exception: pass
st.file_format = 'OPEN_EXR'; st.color_mode = 'RGBA'; st.color_depth = '16'
if "blend" in ARGS:
    bpy.ops.wm.save_as_mainfile(filepath=f"{OUT}/{ROOM}_{LIGHT}.blend"); print("saved blend")
    if "checkonly" in ARGS: sys.exit(0)
path = f"{OUT}/interior_{ROOM}_{LIGHT}.png"; exr = path[:-4] + ".exr"; lexr = path[:-4] + "_ln.exr"
sc.render.use_freestyle = False; sc.render.filepath = exr; bpy.ops.render.render(write_still=True)
vl = sc.view_layers[0]; sc.cycles.samples, sc.cycles.use_denoising = 1, False
vl.material_override = HOLD; sc.render.use_freestyle = True; sc.render.filepath = lexr
for o in list(GHOSTS.values()): o.hide_render = True
bpy.ops.render.render(write_still=True)
post_bpy(exr, path, max(1, round(rx / 700)), lexr)
os.remove(exr); os.remove(lexr)
print("wrote", path)
