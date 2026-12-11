# Brask interior look test: cargo hold + flight deck on the four-pod hull, "Painted + thin lines".
# python look.py <hold|fd> <day|night> [fast]
import sys, os, math, random
ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
RUG = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, RUG)
import bpy, bmesh
from mathutils import Vector
import kit, a2, paint_look
from kit import box, beam, mat, _obj

ROOM = ARGS[0] if ARGS else "hold"
LIGHT = ARGS[1] if len(ARGS) > 1 else "day"
FAST = "fast" in ARGS
STATE = next((a for a in ARGS[2:] if a in ("away", "win")), "away")
OUT = next((a for a in ARGS[2:] if a not in ("fast", "away", "win")), os.path.join(RUG, "out")); os.makedirs(OUT, exist_ok=True)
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
_sp = M['sect'].node_tree.nodes.get("Principled BSDF"); _sp.inputs["Emission Color"].default_value = (0.13, 0.115, 0.105, 1); _sp.inputs["Emission Strength"].default_value = 1.0
paint_look.SKIP.update({"lampglow", "screen_t", "screen_a", "led_g", "led_r", "led_w", "screen_b", "glass", "sect", "cable", "strap", "hazard"})

# new Brask hull (round 10 body + picked chisel nose): main hull stations, then the chisel nose rings
#  (the raked tip ring is placed at its mean x for the interior)
SECS = [(x, r) for x, r in a2.HULL_SECS[:-1]] + [(sum(p[0] for p in R_) / len(R_), [(p[1], p[2]) for p in R_]) for R_ in a2.NOSE_VARIANTS["chisel"]]
def ring_at(x):
    S = SECS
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
    g.visible_camera = False; GHOSTS[o.name] = g
    # shrink the hidden copy 3 cm into the wall so it never sits on a visible face (coincident faces shadow them black)
    bm = bmesh.new(); bm.from_mesh(g.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.normal_update()
    for v in bm.verts: v.co -= v.normal * 0.03
    bm.to_mesh(g.data); bm.free(); return g

def dollhouse(o, x0, x1, floor, top, below=None, ghost=True):
    """roof off above `top`; near side (y < 0.3) cut to waist height above `floor`."""
    if ghost: ghost_of(o)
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
    xs = sorted(set([x0, x1] + [x for x, _ in SECS if x0 < x < x1]))
    bm = bmesh.new(); annulus(bm, xs, lambda x: offset_ring(ring_at(x), lining), ring_at)
    sk = _obj("skin", bm, M['skin']); skin_mats(sk, lining)
    dollhouse(sk, x0, x1, floor, top)
    bm = bmesh.new()
    for x in rib_xs:
        r0 = offset_ring(ring_at(x), lining - 0.02); r1 = offset_ring(ring_at(x), lining + 0.28)
        annulus(bm, [x - 0.16, x + 0.16], lambda _x, r=r1: r, lambda _x, r=r0: r)
    rb = _obj("ribs", bm, M['rib']); dollhouse(rb, x0, x1, floor, top, below=floor + 0.15, ghost=False)   # no hidden copy: its rib feet striped the floor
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
        ld.color = (1.0, 0.78, 0.52); ld.energy = (55 if ROOM == "hold" else 65) * max(s[0], s[1])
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


WIN_C = [None]
WIN_N = [Vector((0, 1, 0))]   # outward normal of the window the captain looks out of
WINS = []   # (centre, axis) of each viewport, for the "outside opens up" reveal
CARD_RECTS = []   # (rect, floor_z) collected while building
def porthole(name, x, z, side, r=0.36, x_axis=False):
    """round viewport through the hull wall: hole in skin + hidden wall, gunmetal ring, thin glass."""
    y = side * 6.2
    bpy.ops.mesh.primitive_cylinder_add(radius=r, depth=4.0, vertices=24, location=(x, y, z), rotation=(math.pi / 2, 0, 0))
    c = bpy.context.object; c.hide_render = True
    for o in (bpy.data.objects.get("skin"), GHOSTS.get("skin")):
        if o: boolean(o, c); apply_mods(o)
    bpy.data.objects.remove(c, do_unlink=True)
    yi = inner_y(x, z, 0.32) * side
    if side > 0:   # only the far ones are seen; near ones exist in the hidden wall (light only)
        bpy.ops.mesh.primitive_torus_add(major_radius=r + 0.05, minor_radius=0.06, location=(x, yi - side * 0.02, z), rotation=(math.pi / 2, 0, 0))
        t = bpy.context.object; t.data.materials.append(M['rib']); keep(t)
        for f in t.data.polygons: f.use_smooth = True
        bpy.ops.mesh.primitive_cylinder_add(radius=r, depth=0.02, vertices=24, location=(x, yi + side * 0.15, z), rotation=(math.pi / 2, 0, 0))
        g = bpy.context.object; g.data.materials.append(M['glass']); keep(g)
        for k in range(4):   # bolt heads round the ring
            a = k * math.pi / 2 + math.pi / 4
            keep(box(f"{name}_bolt{k}", (x + math.cos(a) * (r + 0.05), yi - side * 0.06, z + math.sin(a) * (r + 0.05)), (0.05, 0.03, 0.05), M['yellow'], 0.0))
    WINS.append(Vector((x, yi, z)))
def inner_y(x, z, lin=0.28):
    r = offset_ring(ring_at(x), lin); best = 0
    for (y0, z0), (y1, z1) in zip(r, r[1:] + r[:1]):
        if (z0 - z) * (z1 - z) <= 0 and z0 != z1: best = max(best, y0 + (y1 - y0) * (z - z0) / (z1 - z0))
    return best

def stern_open(objs):
    """C-130 stern: the underside behind the hold floor (x < -22) is ramp + upper door, both open."""
    bm = bmesh.new(); K = a2.SLOPE_K
    pts = [(-21.98, -5.0), (-21.98, F1 + 0.08), (-30.5, F1 + 0.08 + 8.52 * K + 0.3), (-30.5, -5.0)]
    a = [bm.verts.new((x, -4.3, z)) for x, z in pts]; b = [bm.verts.new((x, 4.3, z)) for x, z in pts]
    for i in range(4):
        j = (i + 1) % 4; bm.faces.new((a[i], a[j], b[j], b[i]))
    bm.faces.new(list(reversed(a))); bm.faces.new(b); bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new("sterncut"); bm.to_mesh(me); bm.free(); c = bpy.data.objects.new("sterncut", me); coll.objects.link(c)
    c.hide_render = True
    for o in objs:
        boolean(o, c); apply_mods(o)
    bpy.data.objects.remove(c, do_unlink=True)

# ================================================================== HOLD (new Brask: x -22 .. -4.5, C-130 stern behind)
def build_hold():
    x0, x1, lin = -22.0, -4.5, 0.32
    YW = inner_y(-16.0, 6.0, lin)            # far wall face (~6.9)
    ribs = [-21.9 + 1.5 * i for i in range(12)] + [x1 - 0.25, -23.4, -24.9, -26.4, -27.9]
    sk, rb = shell(-29.2, x1, F1, C2 + 0.6, ribs, lin)
    stern_open([sk, GHOSTS['skin'], rb])
    tailcap = bulkhead("tailcap", -29.05, F1, C2 + 0.6, lin); bpy.data.objects.remove(tailcap, do_unlink=True)   # ghost only
    # forward part (under the galley): galley floor stub at C1, cut back so the hold reads
    keep(box("galley_stub", (-8.2, (3.2 + YW) / 2, C1 + 0.15), (7.6, YW - 3.2, 0.3), M['deck'], 0.02))
    keep(box("galley_stub_edge", (-8.2, 3.18, C1 + 0.15), (7.6, 0.04, 0.3), M['sect'], 0.0))
    keep(box("lowceil", (-11.95, (3.2 + YW) / 2, C1 - 0.1), (0.4, YW - 3.2, 0.5), M['rib'], 0.02))
    # forward bulkhead with the 2.6 m swap hatch
    keep(bulkhead("fwd", x1 + 0.15, F1, C2 + 0.6, lin, (0.2, 2.8, F1, F1 + 2.4)))
    keep(box("fwdhatch", (x1 + 0.05, 1.5, F1 + 1.2), (0.12, 2.6, 2.4), M['rib'], 0.06))
    keep(box("fwdhatch_hz", (x1 - 0.05, 1.5, F1 + 2.5), (0.06, 2.9, 0.16), M['yellow'], 0.0))
    keep(box("fwdhatch_win", (x1 - 0.03, 1.5, F1 + 1.7), (0.04, 0.5, 0.3), M['glass'], 0.0))
    # deck: one wide flat solid floor, wall to wall (runs live in the void under it, out of sight)
    dk, w = deck("deck", x0, x1, F1, lin); keep(dk)
    for y in (-3.0, -1.0, 1.0, 3.0):   # flush tie-down rails
        keep(box(f"tdr{y}", ((x0 + x1) / 2, y, F1 + 0.008), (x1 - x0 - 0.8, 0.07, 0.016), M['rib'], 0.0))
    # stern: frame posts at the hinge line, hinge beam, lowered ramp (leaf + toe) to the sand
    keep(box("hingebeam", (x0 - 0.05, 0, F1 - 0.12), (0.3, 8.6, 0.24), M['rib'], 0.02))
    keep(box("rampsill", (x0 + 0.1, 0, F1 + 0.01), (0.2, 8.4, 0.03), M['yellow'], 0.0))
    gz = -DZ; L = a2.RAMP_L + a2.TOE_L; ang = math.asin((F1 - gz) / L)
    rp = box("ramp", (0, 0, 0), (L, a2.RAMP_W, 0.22), M['deck'], 0.03); keep(rp); rp.rotation_euler.y = -ang
    rp.location = (x0 - L / 2 * math.cos(ang), 0, F1 - 0.11 - L / 2 * math.sin(ang))
    for s in (-1, 1):
        e = box(f"ramp_hz{s}", (0, 0, 0), (L, 0.2, 0.26), M['yellow'], 0.02); keep(e)
        e.rotation_euler.y = -ang; e.location = (rp.location.x, s * (a2.RAMP_W / 2 - 0.1), rp.location.z + 0.03)
        pipe(f"ramp_ram{s}", [(x0 - 0.2, s * 3.9, F1 - 0.5), (x0 - 2.4, s * 3.9, F1 - 1.4)], 0.08, M['pipeS'])
    # far wall: overhead conduit bundle, cable tray, pipes along the lining
    pipe("ow1", [(x0 + 0.3, YW - 0.12, 7.6), (-12.3, YW - 0.12, 7.6)], 0.10, M['pipeB'])
    pipe("ow2", [(x0 + 0.3, YW - 0.3, 7.85), (-12.3, YW - 0.3, 7.85)], 0.07, M['pipeR'])
    pipe("ow3", [(x0 + 0.3, YW - 0.08, 4.0), (-12.3, YW - 0.08, 4.0)], 0.06, M['pipeS'])
    pipe("ow4", [(x0 + 0.3, YW - 0.08, 4.22), (-12.3, YW - 0.08, 4.22)], 0.05, M['pipeR'])
    keep(box("tray", ((x0 + x1) / 2 + 3, YW - 0.45, 4.75), (16.5, 0.5, 0.06), M['rib'], 0.0))
    for i in range(7):
        pipe(f"cab{i}", [(x0 + 0.6, YW - 0.63 + i * 0.06, 4.81), (x1 - 0.6, YW - 0.63 + i * 0.06, 4.81)], 0.025, M['cable'], 6)
    # far catwalk (aft, double-height part) at the upper deck level, rail, ladder down at the stern
    cy0 = YW - 2.0; cxa, cxb = -21.6, -12.2
    keep(box("cw", ((cxa + cxb) / 2, cy0 + 1.0, F2 - 0.1), (cxb - cxa, 2.0, 0.12), M['grate'], 0.0))
    for i in range(int((cxb - cxa) / 0.5) + 1):
        keep(box(f"cwb{i}", (cxa + i * 0.5, cy0 + 1.0, F2 - 0.03), (0.04, 2.0, 0.03), M['rib'], 0.0))
    keep(box("cw_edge", ((cxa + cxb) / 2, cy0, F2 - 0.15), (cxb - cxa, 0.1, 0.25), M['yellow'], 0.0))
    for i in range(7):
        x = cxa + i * 1.5
        keep(box(f"cwp{i}", (x, cy0 + 0.05, F2 + 0.55), (0.06, 0.06, 1.1), M['rib'], 0.0))
        keep(box(f"cwbr{i}", (x, cy0 + 0.95, F2 - 0.45), (0.1, 1.8, 0.12), M['rib'], 0.0))
    pipe("cwrail", [(cxa, cy0 + 0.05, F2 + 1.08), (cxb, cy0 + 0.05, F2 + 1.08)], 0.035, M['yellow'], 8)
    pipe("cwrail2", [(cxa, cy0 + 0.05, F2 + 0.6), (cxb, cy0 + 0.05, F2 + 0.6)], 0.025, M['rib'], 8)
    for s in (0, 1):
        pipe(f"lad{s}", [(-21.3, cy0 - 0.3 + s * 0.55, F1), (-21.3, cy0 - 0.3 + s * 0.55, F2 + 1.0)], 0.03, M['yellow'], 8)
    for i in range(10):
        pipe(f"ladr{i}", [(-21.3, cy0 - 0.3, F1 + 0.3 + i * 0.3), (-21.3, cy0 + 0.25, F1 + 0.3 + i * 0.3)], 0.02, M['rib'], 6)
    # gantry hoist: I-beam on the ceiling centreline, trolley, chain, hook, L crate on slings
    keep(box("gantry", (-16.9, 0, C2 - 0.15), (9.8, 0.3, 0.35), M['yellow'], 0.02))
    for x in (-21.6, -12.1):
        keep(box(f"gantry_hg{x}", (x, 0, C2 + 0.2), (0.3, 0.3, 0.5), M['rib'], 0.0))
    keep(box("trolley", (-16.0, 0, C2 - 0.45), (0.8, 0.6, 0.35), M['dark'], 0.04))
    keep(box("trolley_tab", (-16.0, -0.31, C2 - 0.45), (0.5, 0.02, 0.15), M['crate'], 0.0))
    zc = F1 + 1.9
    pipe("chain", [(-16.0, 0, C2 - 0.65), (-16.0, 0, zc + 1.55)], 0.03, M['dark'], 6)
    keep(box("hookblock", (-16.0, 0, zc + 1.45), (0.25, 0.2, 0.3), M['yellow'], 0.03))
    for sx in (-1, 1):
        for sy in (-1, 1):
            pipe(f"sling{sx}{sy}", [(-16.0, 0, zc + 1.35), (-16.0 + sx * 1.0, sy * 0.5, zc + 1.2)], 0.015, M['dark'], 6)
    crate("hoisted", "L", (-16.0, 0, zc))
    # portholes: upper row over the catwalk, low row in the forward bay (kept clear of cargo so they read)
    LOW = (-10.5, -8.25, -6.0); ZL = F1 + 1.5
    for side in (1, -1):
        for x in (-19.65, -16.65, -13.65): porthole(f"ph{side}{x}", x, F2 + 1.3, side)
        for x in LOW: porthole(f"phl{side}{x}", x, ZL, side)
    for x in LOW:
        r_ = 0.26; yw = YW - 0.05
        CARD_RECTS.append(([(x - r_, yw, ZL - r_), (x + r_, yw, ZL - r_), (x + r_, yw, ZL + r_), (x - r_, yw, ZL + r_)], F1))
    if STATE == "win":
        person(-16.65, YW - 1.1, F2, rot=math.radians(90)); WIN_C[0] = Vector((-16.65, YW, F2 + 1.3))
    else:
        person(-17.8, 1.6, F1, rot=math.radians(-20))
    person(-14.6, -1.8, F1, rot=math.radians(150), suit='olive')
    # half load: strapped stacks aft (either side of the hoist lane) and on the near side forward
    stacks = [((-20.6, 2.6), ["L", "M"]), ((-18.4, 2.8), ["M", "M", "S"]), ((-20.6, -2.8), ["M", "S"]),
              ((-10.4, -2.9), ["L", "L"]), ((-7.2, -3.1), ["M", "M"]), ((-6.4, -1.2), ["L"]), ((-9.0, -0.9), ["M", "S"]),
              ((-12.8, -3.4), ["M"])]
    for i, ((x, y), lv) in enumerate(stacks):
        z = F1; xs = []
        for j, s in enumerate(lv):
            off = 0.0 if s != "S" else (0.3 if j % 2 else -0.2)
            h = crate(f"c{i}_{j}", s, (x + off, y, z)); xs.append({"S": 0.6, "M": 1.2, "L": 2.4}[s]); z += h
        hw = max(xs) / 2 + 0.03
        strap_over(f"st{i}", x - hw, x + hw, y, z, F1)
    crate("loose1", "S", (-13.4, -1.6, F1)); crate("loose2", "S", (-12.7, -1.3, F1))
    # room panel by the stern on the far wall, fire stations, grab rails, lamps
    room_panel("panel", (-21.2, YW - 0.04, F1 + 1.4), (0, -1))
    fire_station("fireA", (-19.0, YW - 0.06, F1 + 1.3)); fire_station("fireB", (-7.1, YW - 0.06, F1 + 1.3))
    grab_rail("grabF", (-21.0, YW - 0.18, F1 + 2.05), (-12.6, YW - 0.18, F1 + 2.05), 'y')
    for i, x in enumerate((-21.15, -18.15, -15.15, -12.9)):
        lamp(f"lmpA{i}", (x + 0.75, YW - 1.4, 8.3), 1.1, 'X')
    for i, x in enumerate((-9.4, -7.1)):
        lamp(f"lmpB{i}", (x, YW - 2.6, C1 - 0.08), 1.2, 'X')
    # hazard floor marking: hoist lane
    for i in range(9):
        keep(box(f"lane{i}", (-21.4 + i * 1.1, 1.2, F1 + 0.006), (0.5, 0.08, 0.01), M['yellow'], 0.0))
        keep(box(f"lane_{i}", (-21.4 + i * 1.1, -1.2, F1 + 0.006), (0.5, 0.08, 0.01), M['yellow'], 0.0))
    return (-15.0, 0.0, 4.0), 28.5


def buttons(name, c, w, h, axis, rows, cols, face=1):
    """grid of small buttons/LEDs on a panel facing +axis*face (axis 'x' or 'y' or 'z')."""
    pal = [M['led'], M['scrA'], M['ledR'], M['ledW'], M['dark'], M['dark'], M['yellow'], M['scrT']]
    for i in range(rows):
        for j in range(cols):
            u = (j + 0.5) / cols - 0.5; v = (i + 0.5) / rows - 0.5; m = random.choice(pal); k = 0.045
            if axis == 'x': p = (c[0] + face * 0.02, c[1] + u * w, c[2] + v * h); sz = (0.03, k, k)
            elif axis == 'y': p = (c[0] + u * w, c[1] + face * 0.02, c[2] + v * h); sz = (k, 0.03, k)
            else: p = (c[0] + u * w, c[1] + v * h, c[2] + 0.02); sz = (k, k, 0.03)
            keep(box(f"{name}_{i}_{j}", p, sz, m, 0.0))

def busy_fd():
    # far-wall console under the window band: angled desk with screens and button rows
    for i, (xa, xb) in enumerate(((22.6, 23.5), (23.6, 24.5))):
        xm = (xa + xb) / 2; yw = inner_y(xm, F2 + 0.6) - 0.05
        keep(box(f"fwc{i}", (xm, yw - 0.28, F2 + 0.27), (xb - xa, 0.56, 0.54), M['dark'], 0.04))
        buttons(f"fwcb{i}", (xm, yw - 0.28, F2 + 0.54), xb - xa - 0.2, 0.4, 'z', 3, 9)
        keep(box(f"fwcs{i}", (xm, yw - 0.04, F2 + 0.75), (0.55, 0.04, 0.3), M['scrB'] if i else M['scrT'], 0.0))
    # overhead-style switch strip on the far upper wall between window frames
    for i, x in enumerate((20.0, 21.4, 22.8)):
        yw = inner_y(x, 6.9) - 0.05
        keep(box(f"swp{i}", (x, yw, 6.95), (1.0, 0.08, 0.45), M['dark'], 0.02))
        buttons(f"swb{i}", (x, yw - 0.04, 6.95), 0.85, 0.32, 'y', 3, 8, -1)
    # big nav/star chart on the far wall by the systems desk
    yw = inner_y(21.6, 6.5) - 0.04
    keep(box("chartfr", (21.6, yw, 6.55), (1.5, 0.06, 0.8), M['dark'], 0.02))
    keep(box("chart", (21.6, yw - 0.035, 6.55), (1.36, 0.02, 0.66), M['scrB'], 0.0))
    # dash: button banks between and under the MFDs, centre pedestal with throttles
    for i, y in enumerate((-1.68, 0.0, 1.68)):
        buttons(f"dashb{i}", (26.95, y, F2 + 1.17), 0.3 if i != 1 else 0.36, 0.5, 'z', 6, 3)
    keep(box("pedestal", (25.9, 0, F2 + 0.45), (1.1, 0.5, 0.9), M['dark'], 0.05))
    buttons("pedb", (25.7, 0, F2 + 0.9), 0.6, 0.36, 'z', 4, 6)
    for k in (-1, 1):
        rot(keep(box(f"throttle{k}", (26.15, k * 0.1, F2 + 1.05), (0.05, 0.05, 0.3), M['rubber'], 0.01)), 'y', math.radians(20))
        keep(box(f"thrknob{k}", (26.2, k * 0.1, F2 + 1.2), (0.09, 0.07, 0.06), M['yellow'] if k > 0 else M['red'], 0.01))
    # near-side low console (below the waist cut) with buttons
    keep(box("nearcon", (25.4, -2.55, F2 + 0.4), (2.4, 0.55, 0.8), M['dark'], 0.04))
    buttons("nearb", (25.4, -2.55, F2 + 0.8), 2.1, 0.4, 'z', 3, 14)
    # captain's chair: armrest pads with buttons, tablet in a clip
    for a in (-1, 1):
        buttons(f"capab{a}", (22.35, a * 0.42, F2 + 0.4 + 0.83), 0.35, 0.08, 'z', 1, 4)
    rot(keep(box("tablet", (22.45, -0.62, F2 + 1.25), (0.28, 0.03, 0.2), M['scrT'], 0.0)), 'z', math.radians(30))
    # loose items: mug on the dash, headset on a seat back, helmet on the systems desk, bag + crate strapped by the lockers,
    # first-aid kit on the aft bulkhead, cable loop, checklist clipboard
    cyl("mug", (27.05, -1.0, F2 + 1.27), 0.045, 0.1, M['white'])
    cyl("headset", (24.95, 0.95, F2 + 1.72), 0.12, 0.05, M['rubber'], 'X')
    bpy.ops.mesh.primitive_uv_sphere_add(radius=0.17, location=(21.2, 3.0, F2 + 1.08), segments=14, ring_count=8)
    h = bpy.context.object; h.data.materials.append(M['white']); keep(h)
    keep(box("visor", (21.2, 2.84, F2 + 1.09), (0.18, 0.05, 0.1), M['glass'], 0.0))
    keep(box("bag", (20.4, 3.2, F2 + 0.25), (0.6, 0.35, 0.5), M['olive'], 0.08))
    crate("fdcrate", "S", (19.75, 2.6, F2)); strap_over("fdst", 19.43, 20.07, 2.6, F2 + 0.6, F2)
    keep(box("medkit", (19.32, 2.2, F2 + 1.4), (0.08, 0.45, 0.32), M['white'], 0.02))
    keep(box("medx1", (19.37, 2.2, F2 + 1.4), (0.02, 0.22, 0.06), M['red'], 0.0)); keep(box("medx2", (19.37, 2.2, F2 + 1.4), (0.02, 0.06, 0.22), M['red'], 0.0))
    keep(box("clip", (21.55, 2.9, F2 + 0.92), (0.24, 0.32, 0.02), M['white'], 0.0))
    pipe("cableloop", [(19.35, -1.4, F2 + 1.0), (19.35, -1.6, F2 + 0.6), (19.35, -1.3, F2 + 0.3)], 0.025, M['cable'], 6)
    # lighting: wall lamp strips along the far side, softer; screen spill lights
    lamp("fdl3", (20.2, inner_y(20.2, 7.2) - 0.1, 7.2), 0.9, 'X'); lamp("fdl4", (23.4, inner_y(23.4, 7.0) - 0.1, 7.0), 0.9, 'X')
    for nm, p, col, e in (("spillD", (26.5, 0, F2 + 1.6), (0.5, 0.85, 0.9), 14), ("spillW", (23.9, 2.2, F2 + 1.0), (0.45, 0.6, 1.0), 9),
                          ("spillC", (21.6, 2.6, F2 + 1.7), (0.45, 0.6, 1.0), 9)):
        ld = bpy.data.lights.new(nm, 'POINT'); ld.color = col; ld.energy = e; ld.shadow_soft_size = 0.4
        lo = bpy.data.objects.new(nm, ld); sc.collection.objects.link(lo); lo.location = p

# ================================================================== FLIGHT DECK
def build_fd():
    x0, x1, lin = 19.0, 28.4, 0.28
    ribs = [19.4, 20.9, 22.4, 23.6]
    SLOPE[0] = (24.8, 7.55, 28.8, 5.95)
    sk, rb = shell(x0, x1, F2, 7.75, ribs, lin)
    # nose console + window band: glass from 6.15 to 7.1 forward of x 23.5 (seated eye height)
    keep(bulkhead("aft", x0 + 0.1, F2, 7.75, lin, (-0.7, 0.7, F2, F2 + 2.0)))
    keep(box("hatchframe", (x0 + 0.28, 0, F2 + 1.0), (0.1, 1.6, 2.1), M['rib'], 0.25))
    dk, w = deck("deck", x0, x1, F2, lin); keep(dk)
    # floor: grating centre aisle over the runs, solid under the seats
    grate_strip("aisle", x0 + 0.4, 23.2, -0.6, 0.6, F2 + 0.005, 0.4)
    for i, c in enumerate((M['pipeR'], M['pipeB'], M['cable'], M['pipeS'])):
        pipe(f"run{i}", [(x0 + 0.4, -0.45 + i * 0.3, F2 - 0.06), (23.2, -0.45 + i * 0.3, F2 - 0.06)], 0.05, c, 8)
    # window band: glass panes in the hull along the nose (near side cut)
    # chisel nose glass: side band (seg 4 + seg 5 of the nose) + the raked windscreen (only in the hidden wall:
    # the cutaway removes it from view, but the daylight still pours in through it)
    for s in (-1, 1):
        for i, (xa, xb) in enumerate(((24.7, 25.55), (25.75, 27.25))):
            ra, rb_ = offset_ring(ring_at(xa), lin - 0.25), offset_ring(ring_at(xb), lin - 0.25)
            ya, yb = (max(p[0] for p in ra) - 0.02) * s, (max(p[0] for p in rb_) - 0.02) * s
            wc = cutter(f"wc{s}{i}", xa + 0.05, xb - 0.05, 1.0 if s > 0 else -8.0, 8.0 if s > 0 else -1.0, 5.95, 6.62)
            for o_ in (sk, GHOSTS['skin']): boolean(o_, wc); apply_mods(o_)
            bpy.data.objects.remove(wc, do_unlink=True)
            if s < 0: continue
            g = box(f"win{s}{i}", ((xa + xb) / 2, (ya + yb) / 2, 6.28), (xb - xa - 0.12, 0.05, 0.62), M['glass'], 0.0); keep(g)
            rot(g, 'z', math.atan2(yb - ya, xb - xa))
            CARD_RECTS.append(([(xa + 0.06, ya, 5.98), (xb - 0.06, yb, 5.98), (xb - 0.06, yb, 6.6), (xa + 0.06, ya, 6.6)], F2))
            keep(box(f"winmul{s}{i}", (xa, ya, 6.28), (0.1, 0.14, 0.8), M['dark'], 0.0))
            keep(box(f"wintop{i}", ((xa + xb) / 2, (ya + yb) / 2, 6.66), (xb - xa, 0.16, 0.08), M['dark'], 0.0))
    wc = cutter("wscreen", 25.75, 30.0, -2.9, 2.9, 6.0, 9.5)
    boolean(GHOSTS['skin'], wc); apply_mods(GHOSTS['skin']); bpy.data.objects.remove(wc, do_unlink=True)
    # front console under the windscreen
    keep(box("dash", (27.35, 0, F2 + 0.55), (1.2, 3.6, 1.1), M['dark'], 0.06))
    rot(keep(box("dashtop", (26.95, 0, F2 + 1.15), (1.0, 3.4, 0.12), M['rib'], 0.03)), 'y', math.radians(-14))
    for i, y in enumerate((-1.25, -0.42, 0.42, 1.25)):
        s_ = box(f"mfd{i}", (26.5, y, F2 + 1.32), (0.04, 0.62, 0.42), M['scrT'] if i % 3 else M['scrA'], 0.0); keep(s_)
        rot(s_, 'y', math.radians(-20))
    # pilot + co-pilot seats (side by side at the window band) with stick consoles
    for s in (-1, 1):
        y = s * 0.95
        keep(box(f"seatbase{s}", (25.4, y, F2 + 0.22), (0.55, 0.45, 0.44), M['rib'], 0.04))
        keep(box(f"seat{s}", (25.4, y, F2 + 0.55), (0.62, 0.6, 0.16), M['seat'], 0.05))
        b = box(f"seatback{s}", (25.02, y, F2 + 1.05), (0.16, 0.6, 0.95), M['seat'], 0.05); keep(b); rot(b, 'y', math.radians(-12))
        keep(box(f"head{s}", (24.9, y, F2 + 1.62), (0.14, 0.34, 0.3), M['seat'], 0.05))
        for a in (-1, 1):
            keep(box(f"arm{s}{a}", (25.45, y + a * 0.36, F2 + 0.78), (0.5, 0.08, 0.06), M['rubber'], 0.02))
        keep(box(f"stickpod{s}", (25.9, y + s * 0.45, F2 + 0.6), (0.4, 0.2, 0.5), M['dark'], 0.03))
        cyl(f"stick{s}", (25.95, y + s * 0.45, F2 + 1.0), 0.03, 0.3, M['rubber'])
        rot(keep(box(f"harness{s}", (25.12, y, F2 + 1.05), (0.03, 0.08, 0.9), M['strap'], 0.0)), 'y', math.radians(-12))
    # captain's chair: raised 0.4 m dais behind the pilots, crew board on an arm
    keep(box("dais", (22.2, 0, F2 + 0.2), (1.6, 1.8, 0.4), M['rib'], 0.06))
    keep(box("dais_hz", (23.01, 0, F2 + 0.38), (0.04, 1.8, 0.05), M['yellow'], 0.0))
    zc = F2 + 0.4
    cyl("cappost", (22.2, 0, zc + 0.2), 0.12, 0.4, M['rib'])
    keep(box("capseat", (22.2, 0, zc + 0.5), (0.7, 0.7, 0.18), M['seat'], 0.06))
    b = box("capback", (21.8, 0, zc + 1.05), (0.18, 0.72, 1.05), M['seat'], 0.06); keep(b); rot(b, 'y', math.radians(-10))
    for a in (-1, 1):
        keep(box(f"caparm{a}", (22.25, a * 0.42, zc + 0.78), (0.6, 0.12, 0.1), M['rubber'], 0.03))
    beam("boardarm", (22.4, 0.55, zc + 0.8), (22.75, 0.62, zc + 1.15), 0.06, 0.06, M['rib']);
    b = box("crewboard", (22.8, 0.45, zc + 1.25), (0.05, 0.55, 0.38), M['scrT'], 0.0); keep(b); rot(b, 'z', math.radians(-25))
    # side stations: engineer/systems desk on the far side, lockers + fire station by the hatch
    keep(box("sysdesk", (21.6, 3.15, F2 + 0.45), (1.5, 0.8, 0.9), M['dark'], 0.05))
    for i in range(3):
        keep(box(f"sysscr{i}", (21.1 + i * 0.5, 3.5, F2 + 1.4), (0.42, 0.05, 0.36), M['scrT'] if i != 1 else M['scrA'], 0.0))
    keep(box("syschair", (21.6, 2.35, F2 + 0.5), (0.5, 0.5, 0.12), M['seat'], 0.04))
    keep(box("syschairback", (21.6, 2.1, F2 + 0.85), (0.5, 0.1, 0.6), M['seat'], 0.04))
    cyl("syschairpost", (21.6, 2.35, F2 + 0.22), 0.05, 0.44, M['rib'])
    for i in range(2):
        keep(box(f"locker{i}", (19.65 + i * 0.62, 3.6, F2 + 1.0), (0.58, 0.5, 2.0), M['olive'], 0.03))
        keep(box(f"lockerv{i}", (19.65 + i * 0.62, 3.34, F2 + 1.75), (0.3, 0.02, 0.1), M['dark'], 0.0))
    fire_station("fireFD", (20.9, 3.6, F2 + 1.3))
    room_panel("panel", (x0 + 0.3, 1.2, F2 + 1.4), (1, 0))
    # overhead: conduit bundle along the far upper wall + cable trays, grab rail on the ceiling frame (0 g)
    for i, (c, r) in enumerate(((M['pipeB'], 0.07), (M['pipeR'], 0.05), (M['pipeS'], 0.05))):
        pipe(f"ovh{i}", [(x0 + 0.3, 3.0 + i * 0.18, 7.45 - i * 0.12), (23.4, 2.8 + i * 0.18, 7.45 - i * 0.12)], r, c, 8)
    grab_rail("grabFD", (20.0, 2.9, F2 + 1.6), (23.4, 2.75, F2 + 1.6), 'y')
    lamp("fdl2", (22.9, 3.0, 7.1), 1.0, 'X')
    # avionics bay below (seen in the near cut): racks with lights
    for i in range(3):
        keep(box(f"rack{i}", (21.0 + i * 1.1, -1.6, AVF + 0.95), (0.8, 0.7, 1.9), M['dark'], 0.03))
    # pilot + captain for scale (pilot seated is implied by the seat; captain standing at the chair)
    if STATE == "win":
        person(26.35, 2.25, F2, rot=math.radians(80)); WIN_C[0] = Vector((26.4, 3.3, 6.28)); WIN_N[0] = Vector((0.3, 1.0, 0.1)).normalized()
    else:
        person(21.6, -0.8, F2, rot=math.radians(10))
    cap = bulkhead("nosecap", x1 - 0.1, F2, 7.75, lin, (-3.0, 3.0, 6.0, 9.0)); g_ = GHOSTS['nosecap']
    bpy.data.objects.remove(cap, do_unlink=True)
    busy_fd()
    return (23.7, 0.0, 6.0), 14.5

AVF = 3.0
tgt, osz = build_hold() if ROOM == "hold" else build_fd()

# lift everything to the landed (kneeling) height
for o in bpy.data.objects:
    if o.type in ('MESH', 'LIGHT') and o not in GROUND and o.name != "sun": o.location.z += DZ

# ---- light
paint_look.apply(sc, sun, coll, 1600)
bg = world.node_tree.nodes["Background"]
VOLS = []

SUNV = Vector((0.15, 0.9, 0.38)).normalized()
def beam_card(rect, floor_z, col, k):
    """rect = 4 world corners of a window opening; sweep them along the light to the floor; additive glow, camera only."""
    D = -SUNV
    bm = bmesh.new(); uv = bm.loops.layers.uv.new()
    a = [bm.verts.new(p) for p in rect]
    b = [bm.verts.new(Vector(p) + D * max(0.2, (p[2] - floor_z) / -D.z)) for p in rect]
    for i in range(4):
        j = (i + 1) % 4; f = bm.faces.new((a[i], a[j], b[j], b[i]))
        for l, u in zip(f.loops, (0, 0, 1, 1)): l[uv].uv = (u, 0)
    me = bpy.data.meshes.new("beam"); bm.to_mesh(me); bm.free(); o = bpy.data.objects.new("beam", me); coll.objects.link(o)
    m = bpy.data.materials.new("beam"); m.use_nodes = True; nt = m.node_tree
    for n in list(nt.nodes):
        if n.type != 'OUTPUT_MATERIAL': nt.nodes.remove(n)
    tc = nt.nodes.new("ShaderNodeUVMap"); sp = nt.nodes.new("ShaderNodeSeparateXYZ"); nt.links.new(tc.outputs[0], sp.inputs[0])
    inv = nt.nodes.new("ShaderNodeMath"); inv.operation = 'SUBTRACT'; inv.inputs[0].default_value = 1.0; nt.links.new(sp.outputs[0], inv.inputs[1])
    pw = nt.nodes.new("ShaderNodeMath"); pw.operation = 'POWER'; pw.inputs[1].default_value = 1.4; nt.links.new(inv.outputs[0], pw.inputs[0])
    mu = nt.nodes.new("ShaderNodeMath"); mu.operation = 'MULTIPLY'; mu.inputs[1].default_value = k; nt.links.new(pw.outputs[0], mu.inputs[0])
    em = nt.nodes.new("ShaderNodeEmission"); em.inputs[0].default_value = (*col, 1); nt.links.new(mu.outputs[0], em.inputs[1])
    tr = nt.nodes.new("ShaderNodeBsdfTransparent"); ad = nt.nodes.new("ShaderNodeAddShader")
    nt.links.new(em.outputs[0], ad.inputs[0]); nt.links.new(tr.outputs[0], ad.inputs[1]); nt.links.new(ad.outputs[0], nt.nodes["Material Output"].inputs[0])
    me.materials.append(m)
    o.visible_shadow = o.visible_diffuse = o.visible_glossy = o.visible_transmission = o.visible_volume_scatter = False
    VOLS.append(o); return o
def haze(x0, x1, y0, y1, z0, z1, dens):
    v = box("haze", ((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2 + DZ), (x1 - x0, y1 - y0, z1 - z0), None, 0.0)
    m = bpy.data.materials.new("haze"); m.use_nodes = True; nt = m.node_tree
    for n in list(nt.nodes):
        if n.type != 'OUTPUT_MATERIAL': nt.nodes.remove(n)
    pv = nt.nodes.new("ShaderNodeVolumePrincipled"); pv.inputs["Density"].default_value = dens; pv.inputs["Anisotropy"].default_value = 0.45
    pv.inputs["Color"].default_value = (1.0, 0.97, 0.92, 1)
    nt.links.new(pv.outputs[0], nt.nodes["Material Output"].inputs["Volume"]); v.data.materials.append(m)
    coll.objects.link(v); sc.collection.objects.unlink(v); VOLS.append(v)
sc.cycles.volume_bounces = 0
for rect, fz in CARD_RECTS:
    rr = [(p[0], p[1], p[2] + DZ) for p in rect]
    if NIGHT: beam_card(rr, fz + DZ, (0.75, 0.8, 0.95), 0.1)
    else: beam_card(rr, fz + DZ, (1.0, 0.9, 0.75), 0.32)
# interior light is the same day and night: the room is closed (ghost shell), only the ramp/windows let daylight in
ld = bpy.data.lights.new("fill", 'AREA'); ld.shape = 'RECTANGLE'
if ROOM == "hold":
    ld.size, ld.size_y, ld.energy, fl = 14, 8, 220, (-14, 1.0, C2 - 0.3 + DZ)
    # lamps in the cut-away ceiling and near wall: they light the room, the fixtures just aren't drawn
    for i, x in enumerate((-21.0, -17.5, -14.0, -10.5, -7.0)):
        for j, (y, z, e) in enumerate(((0.0, (C2 if x < -12 else C1) - 0.15, 170), (-6.0, F1 + 2.6, 90))):
            hl = bpy.data.lights.new(f"hid{i}{j}", 'AREA'); hl.shape = 'RECTANGLE'; hl.size, hl.size_y = 1.4, 0.3
            hl.color = (1.0, 0.8, 0.56); hl.energy = e; ho = bpy.data.objects.new(f"hid{i}{j}", hl); sc.collection.objects.link(ho)
            ho.location = (x, y, z + DZ)
            if j: ho.rotation_euler = (math.radians(55), 0, 0)
else:
    ld.size, ld.size_y, ld.energy, fl = 7, 5, 60, (23.2, 0.0, 7.6 + DZ)
    # cut-away ceiling light panels + cut-away near-wall control stations: unseen, but they light the deck
    # softer than round 7: bigger, dimmer panels, gentler console glow
    hid = [((20.4, 0.0, 7.6), (1.8, 0.6), (1.0, 0.8, 0.58), 42, 0), ((22.3, 0.0, 7.55), (1.8, 0.6), (1.0, 0.8, 0.58), 42, 0),
           ((24.6, 0.3, 7.3), (1.6, 0.6), (1.0, 0.8, 0.58), 32, 0),
           ((21.0, -3.3, F2 + 1.7), (1.4, 0.6), (0.55, 0.8, 0.82), 28, 1), ((23.2, -3.2, F2 + 1.6), (1.4, 0.6), (1.0, 0.68, 0.38), 24, 1),
           ((25.8, -2.7, F2 + 1.5), (1.2, 0.6), (0.55, 0.7, 0.95), 22, 1)]
    for i, (p, sz, col, e, side) in enumerate(hid):
        hl = bpy.data.lights.new(f"hidfd{i}", 'AREA'); hl.shape = 'RECTANGLE'; hl.size, hl.size_y = sz; hl.color = col; hl.energy = e
        ho = bpy.data.objects.new(f"hidfd{i}", hl); sc.collection.objects.link(ho); ho.location = (p[0], p[1], p[2] + DZ)
        if side: ho.rotation_euler = (math.radians(70), 0, 0)
ld.color = (1.0, 0.82, 0.62); fo = bpy.data.objects.new("fill", ld); sc.collection.objects.link(fo); fo.location = fl
if NIGHT:
    bg.inputs[0].default_value = (0.06, 0.065, 0.085, 1); bg.inputs[1].default_value = 0.3
    sun.data.color = (0.78, 0.82, 0.95); sun.data.energy = 0.55; sun.data.angle = math.radians(1.5)
    sun.rotation_euler = (-Vector((0.15, 0.9, 0.38)).normalized()).to_track_quat('-Z', 'Y').to_euler()
    # ramp floodlights pooling on the sand
    if ROOM == "hold":
        for s in (-1, 1):
            ld = bpy.data.lights.new(f"flood{s}", 'SPOT'); ld.energy = 3500; ld.color = (1.0, 0.8, 0.55); ld.spot_size = math.radians(70)
            lo = bpy.data.objects.new(f"flood{s}", ld); sc.collection.objects.link(lo)
            lo.location = (-23.4, s * 3.4, 6.6 + DZ); lo.rotation_euler = (Vector((-6, 0, -6.5))).to_track_quat('-Z', 'Y').to_euler()
else:
    sun.rotation_euler = (-Vector((0.15, 0.9, 0.38)).normalized()).to_track_quat('-Z', 'Y').to_euler()
    sun.data.energy = 3.2; sun.data.angle = math.radians(1.5)
    bg.inputs[1].default_value = 0.55
    for o in bpy.data.objects:   # by day the lamps step back: the windows lead the mood
        if o.type == 'LIGHT' and o.name != "sun": o.data.energy *= 0.85
for m in bpy.data.materials:
    if m.name in ("lampglow", "screen_t", "screen_a", "led_g"):
        continue


def _load(p):
    import numpy as np
    im = bpy.data.images.load(p); w, h = im.size
    a = np.empty(w * h * 4, np.float32); im.pixels.foreach_get(a); bpy.data.images.remove(im)
    return a.reshape(h, w, 4)[::-1]

def post_bpy(exr, png, r, lexr):
    """same paint pass as paint_look.post, using Blender's own image IO (no OpenEXR / PIL on the PC)."""
    import numpy as np
    c = _load(exr); a = np.clip(c[..., 3:4], 0, 1); rgb = paint_look._srgb(c[..., :3])
    if r > 0: rgb = paint_look.kuwahara(rgb, r)
    lum = (rgb @ np.array([0.299, 0.587, 0.114]))[..., None]
    rgb = np.clip(lum + (rgb - lum) * 1.12, 0, 1); rgb = np.clip(0.5 + (rgb - 0.5) * 1.08, 0, 1)
    l = _load(lexr); fa = np.clip(l[..., 3:4], 0, 1); frgb = paint_look._srgb(l[..., :3] / np.maximum(fa, 1e-4))
    rgb = rgb * (1 - fa) + frgb * fa
    return rgb

def save_png(rgb, png):
    import numpy as np
    h, w, _ = rgb.shape; out = np.concatenate([rgb, np.ones((h, w, 1))], -1)[::-1].astype(np.float32).ravel()
    im = bpy.data.images.new("out", w, h, alpha=False); im.pixels.foreach_set(out)
    im.filepath_raw = png; im.file_format = 'PNG'; im.save()

def reveal(rgb, o_rgb, wc, wn, half=42.0, soft=12.0, length=0.8):
    """captain at a window: the outside opens up as a cone from the window, looking out along its normal."""
    import numpy as np
    from bpy_extras.object_utils import world_to_camera_view
    c = wc.copy(); c.z += DZ; p = world_to_camera_view(sc, cam, c); q = world_to_camera_view(sc, cam, c + wn * 3.0)
    H, W = rgb.shape[:2]; yy, xx = np.mgrid[0:H, 0:W]
    ax, ay = p.x * W, (1 - p.y) * H; dx, dy = (q.x - p.x) * W, -(q.y - p.y) * H; dl = max(1e-6, math.hypot(dx, dy)); dx, dy = dx / dl, dy / dl
    vx, vy = xx - ax, yy - ay; r = np.hypot(vx, vy) / W
    along = (vx * dx + vy * dy) / W; ang = np.degrees(np.arccos(np.clip(along / np.maximum(r, 1e-6), -1, 1)))
    cone = np.clip((half - ang) / soft, 0, 1) * np.clip((length - along) / 0.14, 0, 1) * (along > 0)
    disc = np.clip((0.07 - r) / 0.04, 0, 1)
    m = np.maximum(cone, disc)[..., None]; m = m * m * (3 - 2 * m)
    return rgb * (1 - m) + o_rgb * m

# ---- shoot (paint pass + thin lines on top, the same as the hull renders)
HOLD = bpy.data.materials.new("holdout_all"); HOLD.use_nodes = True
_hn = HOLD.node_tree; [_hn.nodes.remove(n) for n in list(_hn.nodes) if n.type == 'BSDF_PRINCIPLED']
_hn.links.new(_hn.nodes.new("ShaderNodeHoldout").outputs[0], _hn.nodes["Material Output"].inputs[0])
rx, ry = (1000, 700) if FAST else (2000, 1400)
d = GC; t = Vector(tgt); t.z += DZ
cam.location = t + d * 200; cd.ortho_scale = osz; cam.rotation_euler = (-d).to_track_quat('-Z', 'Y').to_euler()
sc.render.resolution_x, sc.render.resolution_y = rx, ry
sc.render.line_thickness = 0.5 + 0.45 * rx / 1000
st = sc.render.image_settings
try: st.media_type = 'IMAGE'
except Exception: pass
st.file_format = 'OPEN_EXR'; st.color_mode = 'RGBA'; st.color_depth = '16'
path = f"{OUT}/interior_{ROOM}_{LIGHT}_{STATE}.png"; exr = path[:-4] + ".exr"; lexr = path[:-4] + "_ln.exr"; oexr = path[:-4] + "_out.exr"
# camera sees a calm dark backdrop instead of the world (lighting still uses the real sky)
wn = world.node_tree; bgn = wn.nodes["Background"]; outn = wn.nodes["World Output"]
lp = wn.nodes.new("ShaderNodeLightPath"); dk = wn.nodes.new("ShaderNodeBackground"); dk.inputs[0].default_value = (0.045, 0.045, 0.05, 1); dk.inputs[1].default_value = 1.0
mx = wn.nodes.new("ShaderNodeMixShader"); wn.links.new(lp.outputs["Is Camera Ray"], mx.inputs[0])
wn.links.new(bgn.outputs[0], mx.inputs[1]); wn.links.new(dk.outputs[0], mx.inputs[2])
def inside(on):
    wn.links.new((mx if on else bgn).outputs[0], outn.inputs["Surface"])
    for o in GROUND: o.visible_camera = not on
sc.render.use_freestyle = False
inside(True); sc.render.filepath = exr; bpy.ops.render.render(write_still=True)
if STATE == "win":
    inside(False); sc.render.filepath = oexr; bpy.ops.render.render(write_still=True)
vl = sc.view_layers[0]; sc.cycles.samples, sc.cycles.use_denoising, sc.render.film_transparent = 1, False, True
vl.material_override = HOLD; sc.render.use_freestyle = True; sc.render.filepath = lexr
for o in GROUND + list(GHOSTS.values()) + VOLS: o.hide_render = True
bpy.ops.render.render(write_still=True)
import numpy as np
rgb = post_bpy(exr, None, max(1, round(rx / 700)), lexr)
if STATE == "win":
    from bpy_extras.object_utils import world_to_camera_view
    o_rgb = post_bpy(oexr, None, max(1, round(rx / 700)), lexr)
    save_png(rgb, path[:-4] + "_in.png"); save_png(o_rgb, path[:-4] + "_out.png")   # kept so the reveal can be re-shaped without a render
    rgb = reveal(rgb, o_rgb, WIN_C[0], WIN_N[0])
    os.remove(oexr)
save_png(rgb, path)
os.remove(exr); os.remove(lexr)
print("wrote", path)
