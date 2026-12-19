# Brask R-7 "Burro" expedition rover, greybox+ model (Blender 5.x, run headless).
# blender -b --factory-startup -P burro.py -- OUTDIR [views] [samples]
# X forward, Y left, Z up, metres. Ground z=0. Overall ~7.55 x 2.72 x 2.6 m (mast 3.2).
import bpy, bmesh, math, sys, os
from mathutils import Vector, Matrix

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = argv[0] if argv else os.path.join(os.path.dirname(os.path.abspath(__file__)), "out")
VIEWS = argv[1].split(",") if len(argv) > 1 else ["side", "top", "front34", "rear34", "scale"]
SAMPLES = int(argv[2]) if len(argv) > 2 else 64
os.makedirs(OUT, exist_ok=True)

bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
ROOT = bpy.data.collections.new("Burro"); sc.collection.children.link(ROOT)

# ---------------------------------------------------------------- materials
def mat(name, col, rough=0.7, metal=0.0, emit=None, estr=0.0):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*col, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if emit:
        b.inputs["Emission Color"].default_value = (*emit, 1)
        b.inputs["Emission Strength"].default_value = estr
    return m

def srgb(h):
    h = h.lstrip("#"); c = [int(h[i:i+2], 16) / 255 for i in (0, 2, 4)]
    return tuple(((x + 0.055) / 1.055) ** 2.4 if x > 0.04045 else x / 12.92 for x in c)

def camo_mat():
    m = bpy.data.materials.new("burro_plate"); m.use_nodes = True
    nt = m.node_tree; N = nt.nodes; L = nt.links
    b = N["Principled BSDF"]; b.inputs["Roughness"].default_value = 0.78
    tc = N.new("ShaderNodeTexCoord")
    nz = N.new("ShaderNodeTexNoise"); nz.inputs["Scale"].default_value = 0.55; nz.inputs["Detail"].default_value = 3
    L.new(tc.outputs["Object"], nz.inputs["Vector"])
    cr = N.new("ShaderNodeValToRGB"); cr.color_ramp.interpolation = "CONSTANT"
    e = cr.color_ramp.elements
    e[0].position = 0.0; e[0].color = (*srgb("#a8a291"), 1)
    e[1].position = 0.56; e[1].color = (*srgb("#7d776a"), 1)
    L.new(nz.outputs["Fac"], cr.inputs["Fac"])
    # small rust/grime spots
    nz2 = N.new("ShaderNodeTexNoise"); nz2.inputs["Scale"].default_value = 7.0; nz2.inputs["Detail"].default_value = 6
    L.new(tc.outputs["Object"], nz2.inputs["Vector"])
    cr2 = N.new("ShaderNodeValToRGB"); cr2.color_ramp.elements[0].position = 0.66; cr2.color_ramp.elements[1].position = 0.70
    L.new(nz2.outputs["Fac"], cr2.inputs["Fac"])
    mix = N.new("ShaderNodeMix"); mix.data_type = "RGBA"
    mix.inputs[7].default_value = (*srgb("#8a4f2c"), 1)
    L.new(cr2.outputs["Color"], mix.inputs[0]); L.new(cr.outputs["Color"], mix.inputs[6])
    L.new(mix.outputs[2], b.inputs["Base Color"])
    return m

M = {
    "plate": camo_mat(),
    "frame": mat("burro_frame", srgb("#3b3d3f"), 0.55, 0.6),
    "tyre": mat("burro_tyre", srgb("#1e1e20"), 0.92),
    "hub": mat("burro_hub", srgb("#8d8b84"), 0.45, 0.8),
    "orange": mat("burro_orange", srgb("#d0652a"), 0.5),
    "seat": mat("burro_seat", srgb("#4d4135"), 0.85),
    "dark": mat("burro_dark", srgb("#26282a"), 0.7),
    "lamp": mat("burro_lamp", srgb("#e8eef0"), 0.2, 0, srgb("#f4f1e2"), 6.0),
    "red": mat("burro_red", srgb("#c02018"), 0.3, 0, srgb("#ff2a1a"), 5.0),
    "glass": mat("burro_glass", srgb("#2a3a44"), 0.1, 0.3),
    "crate_olive": mat("burro_crate_olive", srgb("#5b6141"), 0.8),
    "crate_slate": mat("burro_crate_slate", srgb("#4b5966"), 0.8),
    "crate_tan": mat("burro_crate_tan", srgb("#8f7c57"), 0.8),
    "crate_or": mat("burro_crate_or", srgb("#b86b30"), 0.75),
    "suit": mat("cap_suit", srgb("#e6e4dc"), 0.6),
    "visor": mat("cap_visor", srgb("#1a2228"), 0.15, 0.5),
}

# ---------------------------------------------------------------- helpers
def obj_from_bm(bm, name, m, coll=ROOT, smooth=False):
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new(name, me); coll.objects.link(o)
    if m: o.data.materials.append(m)
    if smooth:
        for p in o.data.polygons: p.use_smooth = True
    return o

def loft(name, secs, m, cap=True):
    """secs: list of (x, hw_bot, hw_top, z_bot, z_top, ch) -> chamfered octagon sections along X."""
    bm = bmesh.new(); rings = []
    for (x, wb, wt, zb, zt, ch) in secs:
        chb = min(ch, wb * 0.45, (zt - zb) * 0.45); cht = min(ch, wt * 0.45, (zt - zb) * 0.45)
        pts = [(wb - chb, zb), (wb, zb + chb), (wt, zt - cht), (wt - cht, zt),
               (-wt + cht, zt), (-wt, zt - cht), (-wb, zb + chb), (-wb + chb, zb)]
        rings.append([bm.verts.new((x, y, z)) for (y, z) in pts])
    for a, b in zip(rings, rings[1:]):
        for i in range(8):
            j = (i + 1) % 8
            bm.faces.new((a[i], a[j], b[j], b[i]))
    if cap:
        bm.faces.new(list(reversed(rings[0]))); bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return obj_from_bm(bm, name, m)

def box(name, c, s, m, bevel=0.0, rot=None):
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts: v.co = Vector((v.co.x * s[0], v.co.y * s[1], v.co.z * s[2]))
    if bevel > 0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=1, affect="EDGES")
    o = obj_from_bm(bm, name, m)
    if rot: o.rotation_euler = rot
    o.location = c
    return o

def tube(name, p1, p2, r, m, seg=10):
    p1, p2 = Vector(p1), Vector(p2); d = p2 - p1
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r, radius2=r, depth=d.length)
    o = obj_from_bm(bm, name, m, smooth=True)
    o.location = (p1 + p2) / 2
    o.rotation_mode = "QUATERNION"; o.rotation_quaternion = d.to_track_quat("Z", "Y")
    return o

def cyl(name, c, r, depth, m, axis="Y", seg=24):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r, radius2=r, depth=depth)
    o = obj_from_bm(bm, name, m, smooth=True)
    o.location = c
    if axis == "Y": o.rotation_euler = (math.pi / 2, 0, 0)
    elif axis == "X": o.rotation_euler = (0, math.pi / 2, 0)
    return o

def arch(name, x, y, r, w, m, a0=15, a1=165, th=0.06):
    """curved fender over a wheel at (x, y) centre height WZ."""
    bm = bmesh.new(); n = 14; rows = []
    for i in range(n + 1):
        a = math.radians(a0 + (a1 - a0) * i / n)
        cx, cz = x + r * math.cos(a), WZ + r * math.sin(a)
        ix, iz = x + (r - th) * math.cos(a), WZ + (r - th) * math.sin(a)
        rows.append([bm.verts.new((cx, y - w / 2, cz)), bm.verts.new((cx, y + w / 2, cz)),
                     bm.verts.new((ix, y + w / 2, iz)), bm.verts.new((ix, y - w / 2, iz))])
    for a, b in zip(rows, rows[1:]):
        for i in range(4):
            j = (i + 1) % 4; bm.faces.new((a[i], a[j], b[j], b[i]))
    bm.faces.new(rows[0]); bm.faces.new(list(reversed(rows[-1])))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return obj_from_bm(bm, name, m)

def bevel_mod(o, w=0.02):
    md = o.modifiers.new("bev", "BEVEL"); md.width = w; md.segments = 2; md.limit_method = "ANGLE"

# ---------------------------------------------------------------- dimensions
WR, WW = 0.62, 0.48          # wheel radius / width  (1.24 m tyres)
WZ = WR
WY = 1.12                    # wheel centre |y|  -> track outer 2.72 m
AXLES = {"F": 2.30, "M": -1.45, "R": -2.87}
SILL = 1.32                  # top of tub sides
FLOOR = 0.98                 # cab floor
ROOF = 2.42                  # roll cage top
X_NOSE, X_COWL, X_CAB_R, X_TAIL = 3.55, 1.80, -1.62, -3.42

# ---------------------------------------------------------------- body
# lower tub, nose to tail (plan narrows to a chamfered point at the nose)
loft("body_tub", [
    (X_TAIL, 0.98, 1.00, 0.78, 1.36, 0.12),
    (X_CAB_R, 0.98, 1.02, 0.74, 1.36, 0.12),
    (X_COWL, 0.98, 1.02, 0.72, 1.36, 0.12),
    (2.65, 0.92, 0.98, 0.74, 1.40, 0.14),
    (3.30, 0.62, 0.70, 0.84, 1.24, 0.16),
    (X_NOSE, 0.30, 0.34, 0.92, 1.12, 0.10),
], M["plate"])
# hood wedge (chamfered faceted bonnet like the Brask nose)
loft("body_hood", [
    (X_COWL - 0.05, 0.96, 0.80, 1.34, 1.62, 0.16),
    (2.60, 0.92, 0.70, 1.38, 1.52, 0.14),
    (3.28, 0.62, 0.42, 1.22, 1.32, 0.08),
], M["plate"])
# cowl / dash shroud
box("body_dash", (1.72, 0, 1.55), (0.22, 1.9, 0.34), M["dark"], 0.03)
# windscreen: short raked pane in the cage front
loft("body_screen", [(1.86, 0.88, 0.86, 1.62, 1.66, 0.02), (1.40, 0.86, 0.84, 2.30, 2.34, 0.02)], M["glass"])
# rear module (closed, holds cell + kit), chamfered roof edges
loft("body_rear", [
    (X_TAIL, 1.02, 0.92, 0.80, 1.98, 0.20),
    (X_CAB_R + 0.02, 1.02, 0.92, 0.80, 1.98, 0.20),
], M["plate"])
# rear module side lockers with orange latches (yard rule: orange = for hands)
for s in (1, -1):
    for i, x in enumerate((-2.05, -2.75)):
        box(f"locker_{'L' if s>0 else 'R'}{i}", (x, s * 1.07, 1.50), (0.62, 0.14, 0.52), M["plate"], 0.03)
        box(f"latch_{'L' if s>0 else 'R'}{i}", (x, s * 1.145, 1.62), (0.10, 0.02, 0.05), M["orange"])
# cab floor + side sills + seat rows
box("cab_floor", ((X_COWL + X_CAB_R) / 2, 0, FLOOR), (X_COWL - X_CAB_R, 1.9, 0.06), M["dark"])
# panels on tub sides, gives plate rhythm (1.5 m frame grid of the maker)
for s in (1, -1):
    for x in (-0.85, 0.65):
        box(f"plate_{s}_{x}", (x, s * 1.005, 1.05), (1.38, 0.03, 0.42), M["plate"], 0.015)
# low half-door plates (open cab above hip height)
for s in (1, -1):
    for i, (x0, x1) in enumerate(((0.48, 1.74), (-1.56, 0.36))):
        box(f"door_{'L' if s>0 else 'R'}{i}", ((x0 + x1) / 2, s * 0.99, 1.47), (x1 - x0, 0.05, 0.30), M["plate"], 0.012)
SEAT_ROWS = [1.02, 0.16, -0.74]
SEATS = []
for r, x in enumerate(SEAT_ROWS):
    for s in (1, -1):
        y = s * 0.46; n = f"seat_{r}{'L' if s>0 else 'R'}"
        box(n + "_base", (x, y, FLOOR + 0.30), (0.52, 0.52, 0.16), M["seat"], 0.04)
        box(n + "_back", (x - 0.28, y, FLOOR + 0.72), (0.12, 0.50, 0.62), M["seat"], 0.04, (0, math.radians(-12), 0))
        SEATS.append((n, (x, y, FLOOR + 0.38)))
# steering wheel (left seat drives)
tube("steer_col", (1.62, 0.46, 1.45), (1.38, 0.46, 1.68), 0.03, M["dark"])
w = cyl("steer_wheel", (1.36, 0.46, 1.70), 0.19, 0.04, M["dark"], axis="Z"); w.rotation_euler = (0, math.radians(-55), 0)
box("dash_screen", (1.60, -0.25, 1.74), (0.04, 0.45, 0.22), M["glass"], 0.0, (0, math.radians(-20), 0))

# ---------------------------------------------------------------- roll cage (dark tube)
R_C = 0.045
cage = [
    # A pillars from cowl corners to front roof corners
    ((1.86, 0.90, 1.64), (1.36, 0.86, ROOF)), ((1.86, -0.90, 1.64), (1.36, -0.86, ROOF)),
    # roof side rails
    ((1.36, 0.86, ROOF), (X_CAB_R, 0.86, ROOF)), ((1.36, -0.86, ROOF), (X_CAB_R, -0.86, ROOF)),
    # roof cross bars
    ((1.36, 0.86, ROOF), (1.36, -0.86, ROOF)), ((0.42, 0.86, ROOF), (0.42, -0.86, ROOF)),
    ((X_CAB_R, 0.86, ROOF), (X_CAB_R, -0.86, ROOF)),
    # B / C hoops (sill to roof)
    ((0.42, 0.98, SILL), (0.42, 0.86, ROOF)), ((0.42, -0.98, SILL), (0.42, -0.86, ROOF)),
    ((X_CAB_R, 0.98, SILL), (X_CAB_R, 0.86, ROOF)), ((X_CAB_R, -0.98, SILL), (X_CAB_R, -0.86, ROOF)),
    # side door bars (open cab, bar at hip height)
    ((1.72, 1.00, 1.74), (0.42, 0.96, 1.80)), ((1.72, -1.00, 1.74), (0.42, -0.96, 1.80)),
    ((0.42, 0.96, 1.80), (X_CAB_R, 0.96, 1.80)), ((0.42, -0.96, 1.80), (X_CAB_R, -0.96, 1.80)),
    # rear module to roof brace
    ((X_CAB_R, 0.86, ROOF), (-2.20, 0.90, 1.98)), ((X_CAB_R, -0.86, ROOF), (-2.20, -0.90, 1.98)),
]
for i, (a, b) in enumerate(cage):
    tube(f"cage_{i}", a, b, R_C, M["frame"])
# roof hatch ring + gunner ring (above row 3)
ring = bpy.data.objects.new("turret_ring", None); ROOT.objects.link(ring)
bm = bmesh.new(); bmesh.ops.create_circle(bm, cap_ends=False, segments=28, radius=0.48)
tor = obj_from_bm(bm, "turret_ring_tube", M["frame"])
tor.location = (-0.74, 0, ROOF + 0.02)
md = tor.modifiers.new("skin", "SCREW"); md.angle = 0; md.screw_offset = 0; md.steps = 1
tor.modifiers.remove(md)
bpy.context.view_layer.update()
# make the ring a real tube: use curve bevel
cu = bpy.data.curves.new("ring_curve", "CURVE"); cu.dimensions = "3D"; cu.bevel_depth = 0.05; cu.bevel_resolution = 3
sp = cu.splines.new("NURBS"); n = 24; sp.points.add(n - 1)
for i in range(n):
    a = 2 * math.pi * i / n; sp.points[i].co = (0.48 * math.cos(a), 0.48 * math.sin(a), 0, 1)
sp.use_cyclic_u = True; sp.order_u = 3
ringo = bpy.data.objects.new("turret_ring", cu); ROOT.objects.link(ringo); ringo.location = (-0.74, 0, ROOF + 0.04)
ringo.data.materials.append(M["frame"])
bpy.data.objects.remove(tor); bpy.data.objects.remove(ring)
# pintle machine gun on the ring (turns with the gunner)
tube("turret_post", (-0.74, -0.48, ROOF + 0.04), (-0.74, -0.48, ROOF + 0.42), 0.04, M["frame"])
box("turret_gun", (-0.52, -0.48, ROOF + 0.48), (0.62, 0.12, 0.14), M["dark"], 0.02)
tube("turret_barrel", (-0.20, -0.48, ROOF + 0.50), (0.32, -0.48, ROOF + 0.50), 0.025, M["dark"])
box("turret_shield", (-0.30, -0.48, ROOF + 0.58), (0.04, 0.40, 0.30), M["plate"], 0.01)
box("turret_ammo", (-0.70, -0.36, ROOF + 0.42), (0.22, 0.12, 0.14), M["crate_olive"], 0.01)
# light bar on the cage front
box("lightbar_housing", (1.36, 0, ROOF + 0.09), (0.10, 1.30, 0.10), M["dark"], 0.01)
box("lightbar_lamps", (1.42, 0, ROOF + 0.09), (0.02, 1.22, 0.06), M["lamp"])

# ---------------------------------------------------------------- rack + crates on the rear module
RT = 1.98
for s in (1, -1):
    tube(f"rack_side_{s}", (-3.30, s * 0.90, RT + 0.34), (X_CAB_R - 0.10, s * 0.90, RT + 0.34), 0.025, M["frame"])
    for x in (-3.30, -2.48, X_CAB_R - 0.10):
        tube(f"rack_post_{s}_{x}", (x, s * 0.90, RT), (x, s * 0.90, RT + 0.34), 0.025, M["frame"])
for x in (-3.30, X_CAB_R - 0.10):
    tube(f"rack_end_{x}", (x, 0.90, RT + 0.34), (x, -0.90, RT + 0.34), 0.025, M["frame"])
crates = [((-1.95, 0.45), (0.55, 0.70, 0.40), "crate_olive"), ((-1.95, -0.40), (0.55, 0.60, 0.34), "crate_slate"),
          ((-2.55, 0.42), (0.55, 0.66, 0.30), "crate_tan"), ((-2.55, -0.35), (0.55, 0.60, 0.44), "crate_olive"),
          ((-3.05, 0.0), (0.38, 1.20, 0.32), "crate_slate"), ((-2.55, -0.35), (0.40, 0.40, 0.18), "crate_or")]
for i, ((x, y), s, m) in enumerate(crates):
    zoff = 0.44 if i == 5 else 0
    box(f"crate_{i}", (x, y, RT + s[2] / 2 + 0.02 + zoff), s, M[m], 0.02)
    box(f"crate_strap_{i}", (x, y, RT + s[2] / 2 + 0.02 + zoff), (0.05, s[1] + 0.01, s[2] + 0.01), M["orange"])

# ---------------------------------------------------------------- scanner mast (rear right, folds forward)
MX, MY = -3.12, -0.78
tube("scanner_mast", (MX, MY, RT), (MX, MY, RT + 0.62), 0.06, M["frame"])
tube("scanner_arm", (MX, MY, RT + 0.62), (MX + 0.30, MY, RT + 1.00), 0.045, M["frame"])
box("scanner_head", (MX + 0.36, MY, RT + 1.12), (0.22, 0.42, 0.26), M["plate"], 0.03)
for s in (1, -1):
    cyl(f"scanner_lens_{s}", (MX + 0.48, MY + s * 0.11, RT + 1.12), 0.07, 0.04, M["glass"], axis="X")
box("scanner_tip", (MX + 0.36, MY, RT + 1.27), (0.06, 0.06, 0.06), M["red"])
# whip antenna (sways in game)
tube("antenna_whip", (-3.30, 0.86, RT + 0.34), (-3.36, 0.86, RT + 1.55), 0.008, M["dark"], seg=6)

# ---------------------------------------------------------------- front: bumper, winch, lamps
box("bumper", (3.48, 0, 0.82), (0.22, 1.30, 0.22), M["frame"], 0.03)
cyl("winch_drum", (3.56, 0, 0.82), 0.12, 0.52, M["dark"], axis="Y")
box("winch_fairlead", (3.66, 0, 0.82), (0.06, 0.22, 0.12), M["orange"], 0.01)
tube("winch_hook", (3.70, 0, 0.82), (3.76, 0, 0.70), 0.025, M["orange"])
for s in (1, -1):
    box(f"headlamp_{s}", (3.20, s * 0.66, 1.20), (0.08, 0.26, 0.06), M["lamp"], 0.0, (0, 0, s * math.radians(-28)))
    box(f"tow_eye_{s}", (3.52, s * 0.50, 0.66), (0.08, 0.05, 0.10), M["orange"])
# rear: spare wheel, tail lamps, hitch, ladder
cyl("spare_tyre", (X_TAIL - 0.18, 0.30, 1.42), 0.50, 0.30, M["tyre"], axis="X", seg=28)
cyl("spare_hub", (X_TAIL - 0.34, 0.30, 1.42), 0.24, 0.04, M["hub"], axis="X")
for s in (1, -1):
    box(f"taillamp_{s}", (X_TAIL - 0.02, s * 0.88, 1.70), (0.03, 0.16, 0.10), M["red"])
box("hitch", (X_TAIL - 0.12, 0, 0.74), (0.26, 0.20, 0.10), M["frame"])
for i in range(5):
    box(f"rear_ladder_{i}", (X_TAIL - 0.05, -0.62, 0.95 + i * 0.25), (0.04, 0.40, 0.035), M["frame"])
# side steps between front and middle wheels
for s in (1, -1):
    box(f"step_{s}", (0.30, s * 1.06, 0.62), (1.80, 0.26, 0.05), M["frame"], 0.01)
    box(f"grab_{s}", (1.10, s * 1.01, 1.55), (0.30, 0.04, 0.04), M["orange"])

# ---------------------------------------------------------------- wheels, suspension, fenders
WHEELS = []
for k, x in AXLES.items():
    for s in (1, -1):
        side = "L" if s > 0 else "R"; y = s * WY; n = f"wheel_{k}{side}"
        t = cyl(n, (x, y, WZ), WR, WW, M["tyre"], seg=32)
        bv = t.modifiers.new("bev", "BEVEL"); bv.width = 0.09; bv.segments = 4; bv.limit_method = "ANGLE"
        # tread blocks
        for i in range(16):
            a = 2 * math.pi * i / 16
            box(f"{n}_tread{i}", (x + (WR - 0.013) * math.cos(a), y, WZ + (WR - 0.013) * math.sin(a)),
                (0.10, WW * 0.86, 0.05), M["tyre"], 0.0, (0, -a + math.pi / 2, 0))
        cyl(n + "_hub", (x, y + s * (WW / 2 + 0.005), WZ), 0.30, 0.05, M["hub"], seg=20)
        cyl(n + "_cap", (x, y + s * (WW / 2 + 0.03), WZ), 0.11, 0.05, M["dark"], seg=12)
        # trailing arm + damper (Brask gear struts reused)
        tube(n + "_arm", (x, y, WZ), (x + (0.0), s * 0.70, 0.78), 0.06, M["frame"])
        tube(n + "_damper", (x + 0.12, s * 0.82, WZ + 0.12), (x + 0.22, s * 0.86, 1.28), 0.05, M["orange"])
        arch(n + "_fender", x, y, WR + 0.12, WW + 0.04, M["plate"], 28, 152, 0.05)
        WHEELS.append(n)
# chassis rails underneath
for s in (1, -1):
    tube(f"rail_{s}", (X_TAIL + 0.1, s * 0.55, 0.66), (3.30, s * 0.40, 0.70), 0.07, M["frame"])

for o in ROOT.objects:
    if o.type == "MESH" and o.name.startswith(("body_", "locker_", "plate_", "crate_", "bumper", "scanner_head", "seat_")):
        bevel_mod(o, 0.015)

# ---------------------------------------------------------------- captain for scale (1.80 m white suit greybox)
CAP = bpy.data.collections.new("Captain"); sc.collection.children.link(CAP)
def cap_fig(px, py, yaw=0.0):
    parts = []
    def add(o): CAP.objects.link(o); ROOT.objects.unlink(o); parts.append(o); return o
    for s in (1, -1):
        add(tube(f"cap_leg{s}", (0, s * 0.11, 0.05), (0, s * 0.10, 0.90), 0.085, M["suit"]))
        add(box(f"cap_boot{s}", (0.05, s * 0.11, 0.06), (0.28, 0.12, 0.12), M["dark"], 0.03))
        add(tube(f"cap_arm{s}", (0, s * 0.25, 1.42), (0.05, s * 0.28, 0.86), 0.06, M["suit"]))
    add(box("cap_torso", (0, 0, 1.20), (0.26, 0.42, 0.62), M["suit"], 0.08))
    add(box("cap_pack", (-0.20, 0, 1.25), (0.16, 0.36, 0.48), M["suit"], 0.05))
    bm = bmesh.new(); bmesh.ops.create_uvsphere(bm, u_segments=20, v_segments=12, radius=0.15)
    h = add(obj_from_bm(bm, "cap_helmet", M["suit"], smooth=True)); h.location = (0, 0, 1.64)
    bm = bmesh.new(); bmesh.ops.create_uvsphere(bm, u_segments=20, v_segments=12, radius=0.12)
    v = add(obj_from_bm(bm, "cap_visor", M["visor"], smooth=True)); v.location = (0.06, 0, 1.65); v.scale = (0.8, 1, 0.8)
    piv = bpy.data.objects.new("captain", None); CAP.objects.link(piv)
    for p in parts: p.parent = piv
    piv.location = (px, py, 0); piv.rotation_euler = (0, 0, yaw)
    return piv
captain = cap_fig(-4.40, -0.60, math.radians(160))

# ---------------------------------------------------------------- stage, light, cameras
bpy.ops.mesh.primitive_plane_add(size=60, location=(0, 0, 0)); g = bpy.context.object; g.name = "ground"
g.is_shadow_catcher = True
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
w.node_tree.nodes["Background"].inputs[0].default_value = (*srgb("#9fb0c0"), 1)
w.node_tree.nodes["Background"].inputs[1].default_value = 0.55
sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN")); sc.collection.objects.link(sun)
sun.data.energy = 3.6; sun.data.color = srgb("#fff0dc"); sun.data.angle = math.radians(3)
sun.rotation_euler = (math.radians(42), 0, math.radians(-30))

sc.render.engine = "CYCLES"; sc.cycles.samples = SAMPLES; sc.cycles.use_denoising = True
try:
    prefs = bpy.context.preferences.addons["cycles"].preferences
    prefs.compute_device_type = "OPTIX"; prefs.get_devices()
    for d in prefs.devices: d.use = True
    sc.cycles.device = "GPU"
except Exception as e:
    print("GPU off:", e)
sc.render.film_transparent = True
sc.view_settings.view_transform = "AgX"; sc.view_settings.look = "AgX - Medium High Contrast"

def cam(name, loc, target, ortho):
    c = bpy.data.objects.new(name, bpy.data.cameras.new(name)); sc.collection.objects.link(c)
    c.location = loc
    c.rotation_mode = "QUATERNION"; c.rotation_quaternion = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y")
    c.data.type = "ORTHO"; c.data.ortho_scale = ortho; c.data.clip_end = 200
    return c

C = (0.0, 0, 1.3)
def corner(az_deg, el_deg, dist=30, tgt=C):
    a, e = math.radians(az_deg), math.radians(el_deg)
    return (tgt[0] + dist * math.cos(e) * math.cos(a), tgt[1] + dist * math.cos(e) * math.sin(a), tgt[2] + dist * math.sin(e))

VIEWDEF = {
    # nose to the LEFT (as in Grigor's sheet): camera on +Y looking -Y
    "side": (cam("cam_side", (0, 30, 1.45), (0, 0, 1.45), 9.4), (1800, 900), False),
    "top": (cam("cam_top", (0, 0, 30), (0, 0, 0), 9.4), (1800, 900), False),
    "front34": (cam("cam_f34", corner(135 - 180 + 90, 35), C, 9.0), (1600, 1100), False),
    "rear34": (cam("cam_r34", corner(-135 + 180 + 90 + 90, 35), C, 9.0), (1600, 1100), False),
    "scale": (cam("cam_scale", (0, 30, 1.45), (0, 0, 1.45), 11.0), (1800, 900), True),
    "game": (cam("cam_game", corner(-135, 35), C, 14.0), (1600, 1100), True),
}
# top view: nose left -> rotate camera so +X points left on screen
VIEWDEF["top"][0].rotation_mode = "XYZ"; VIEWDEF["top"][0].rotation_euler = (0, 0, math.radians(180))
VIEWDEF["front34"][0].location = corner(45 + 90, 35)  # front-left corner (nose toward camera-left)
VIEWDEF["front34"][0].rotation_quaternion = (Vector(C) - VIEWDEF["front34"][0].location).to_track_quat("-Z", "Y")
VIEWDEF["rear34"][0].location = corner(-45 - 90 + 360 - 90 - 90 + 90, 35)
VIEWDEF["rear34"][0].location = corner(-135, 35)
VIEWDEF["rear34"][0].rotation_quaternion = (Vector(C) - VIEWDEF["rear34"][0].location).to_track_quat("-Z", "Y")
VIEWDEF["front34"][0].location = corner(45, 35)
VIEWDEF["front34"][0].rotation_quaternion = (Vector(C) - VIEWDEF["front34"][0].location).to_track_quat("-Z", "Y")

for v in VIEWS:
    if v not in VIEWDEF: continue
    c, (rx, ry), show_cap = VIEWDEF[v]
    CAP.hide_render = not show_cap
    sc.camera = c; sc.render.resolution_x = rx; sc.render.resolution_y = ry
    sc.render.filepath = os.path.join(OUT, f"burro_{v}.png")
    bpy.ops.render.render(write_still=True)
    print("WROTE", sc.render.filepath)

def hold_view():
    # Brask hold (layout v3): floor 17.5 m x 11 m, ramp 6.9 m x 8.4 m at the stern. Floor 1.8 m up (kneeled, assumed).
    HC = bpy.data.collections.new("Hold"); sc.collection.children.link(HC)
    grey = mat("hold_grey", srgb("#6d6c66"), 0.85); deck = mat("hold_deck", srgb("#55544f"), 0.9)
    FZ = 1.8
    def hb(n, c, s_, m):
        o = box(n, c, s_, m); ROOT.objects.unlink(o); HC.objects.link(o); return o
    hb("hold_floor", (8.75, 0, FZ - 0.1), (17.5, 11.0, 0.2), deck)
    hb("hold_wall_fwd", (17.6, 0, FZ + 3.0), (0.2, 11.0, 6.0), grey)
    hb("hold_wall_far", (8.75, 5.6, FZ + 3.0), (17.5, 0.2, 6.0), grey)
    for i in range(1, 12):  # frame ribs every 1.5 m (maker grid)
        hb(f"hold_rib{i}", (i * 1.5, 5.45, FZ + 3.0), (0.18, 0.1, 6.0), grey)
    ang = math.asin(FZ / 6.9)
    r = hb("hold_ramp", (-6.9 * math.cos(ang) / 2, 0, FZ / 2 - 0.05), (6.9, 8.4, 0.12), deck)
    r.rotation_euler = (0, -ang, 0)
    # standard cargo boxes (1.2 m) stacked forward
    for i in range(4):
        for j in range(3):
            hb(f"cargo_{i}_{j}", (13.5 + i * 1.25, -2.0 + j * 1.25, FZ + 0.6), (1.2, 1.2, 1.2), M["crate_slate"] if (i + j) % 2 else M["crate_olive"])
    # move rover: parked at the ramp end, nose toward the ramp (-X), on the deck
    piv = bpy.data.objects.new("burro_root", None); sc.collection.objects.link(piv)
    for o in ROOT.objects:
        if o.parent is None: o.parent = piv
    piv.location = (5.0, 0.6, FZ); piv.rotation_euler = (0, 0, math.pi)
    captain.location = (5.2, -2.4, FZ); captain.rotation_euler = (0, 0, math.radians(200))
    g.location.z = 0
    c = cam("cam_hold", corner(-135, 35, 60, (5.0, 0, 2.5)), (5.0, 0, 2.5), 27.0)
    CAP.hide_render = False
    sc.camera = c; sc.render.resolution_x = 1800; sc.render.resolution_y = 1100
    sc.render.filepath = os.path.join(OUT, "burro_hold.png"); bpy.ops.render.render(write_still=True)
    print("WROTE", sc.render.filepath)
    # ramp check: approach angle needed vs available
    print("RAMP slope deg %.1f" % math.degrees(ang))

# dims report (Pip)
mn = Vector((1e9,) * 3); mx = Vector((-1e9,) * 3)
for o in ROOT.objects:
    if o.type not in ("MESH", "CURVE"): continue
    for c in o.bound_box:
        p = o.matrix_world @ Vector(c); mn = Vector(map(min, mn, p)); mx = Vector(map(max, mx, p))
print("DIMS L %.2f W %.2f H %.2f  zmin %.3f" % (mx.x - mn.x, mx.y - mn.y, mx.z - mn.z, mn.z))
print("SEATS", SEATS)
def export_game():
    """game glb: static body joined, moving parts as named objects (Godot reads names)."""
    # seated riders (greybox, white suit), hidden in game until someone sits
    def rider(n, x, y, stand=False):
        parts = []
        z0 = FLOOR
        if stand:
            parts += [tube(n + "_leg", (x, y, z0 + 0.4), (x, y, z0 + 1.25), 0.09, M["suit"]),
                      box(n + "_torso", (x, y, z0 + 1.55), (0.26, 0.40, 0.60), M["suit"], 0.07)]
            hz = z0 + 2.0
        else:
            parts += [tube(n + "_thigh", (x, y, z0 + 0.48), (x + 0.42, y, z0 + 0.50), 0.085, M["suit"]),
                      tube(n + "_shin", (x + 0.42, y, z0 + 0.50), (x + 0.48, y, z0 + 0.06), 0.07, M["suit"]),
                      box(n + "_torso", (x - 0.08, y, z0 + 0.80), (0.26, 0.40, 0.56), M["suit"], 0.07)]
            hz = z0 + 1.22
        bm = bmesh.new(); bmesh.ops.create_uvsphere(bm, u_segments=14, v_segments=9, radius=0.15)
        h = obj_from_bm(bm, n + "_head", M["suit"], smooth=True); h.location = (x - (0 if stand else 0.06), y, hz)
        bm = bmesh.new(); bmesh.ops.create_uvsphere(bm, u_segments=14, v_segments=9, radius=0.11)
        v = obj_from_bm(bm, n + "_visor", M["visor"], smooth=True); v.location = (x + 0.06 - (0 if stand else 0.06), y, hz + 0.01)
        return parts + [h, v]
    groups = {}
    for i, (sn, (x, y, z)) in enumerate(SEATS):
        groups[f"rider_{i}"] = rider(f"rider_{i}", x, y)
    groups["rider_gunner"] = rider("rider_gunner", -0.74, -0.30, stand=True)
    for o in list(ROOT.objects):
        n = o.name
        if n.startswith("wheel_"):
            key = "_".join(n.split("_")[:2])          # wheel_FL ...
            if n.endswith("_arm") or n.endswith("_damper") or n.endswith("_fender"):
                key = "body"
        elif n.startswith("turret_"):
            key = "turret"
        elif n.startswith("scanner_"):
            key = "scanner"
        elif n.startswith("antenna"):
            key = "antenna"
        elif n.startswith("rider_"):
            continue
        else:
            key = "body"
        groups.setdefault(key, []).append(o)
    # apply modifiers, join each group
    dg = bpy.context.evaluated_depsgraph_get()
    for key, objs in groups.items():
        meshes = []
        for o in objs:
            if o.type == "CURVE":
                bpy.context.view_layer.objects.active = o
                o.select_set(True)
                me = bpy.data.meshes.new_from_object(o.evaluated_get(dg))
                no = bpy.data.objects.new(o.name + "_m", me); ROOT.objects.link(no); no.matrix_world = o.matrix_world
                for m in o.data.materials: me.materials.append(m)
                bpy.data.objects.remove(o); o = no
            for md in list(o.modifiers):
                bpy.context.view_layer.objects.active = o
                bpy.ops.object.modifier_apply(modifier=md.name)
            meshes.append(o)
        bpy.ops.object.select_all(action="DESELECT")
        for o in meshes: o.select_set(True)
        bpy.context.view_layer.objects.active = meshes[0]
        if len(meshes) > 1:
            bpy.ops.object.join()
        j = bpy.context.view_layer.objects.active
        j.name = key; j.data.name = key
        # pivot: wheels at their hub, turret at the ring, scanner at the mast foot
        piv = None
        if key.startswith("wheel_"):
            k = key.split("_")[1]
            piv = Vector((AXLES[k[0]], WY if k[1] == "L" else -WY, WZ))
        elif key == "turret": piv = Vector((-0.74, 0, ROOF + 0.04))
        elif key == "scanner": piv = Vector((MX, MY, RT))
        elif key == "antenna": piv = Vector((-3.30, 0.86, RT + 0.34))
        elif key.startswith("rider_"): piv = None
        if piv is not None:
            bpy.context.scene.cursor.location = piv
            bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
    for o in list(CAP.objects): bpy.data.objects.remove(o)
    bpy.data.objects.remove(g)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "burro_game.glb"), export_apply=True, export_yup=True)
    print("WROTE game glb", sorted(groups.keys()))

if "gameglb" in VIEWS:
    export_game()
if "hold" in VIEWS:
    hold_view()
if "glb" in VIEWS and "hold" not in VIEWS:
    CAP.hide_render = True
    for o in list(CAP.objects): bpy.data.objects.remove(o)
    bpy.data.objects.remove(g)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "burro.glb"), export_apply=True)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "burro.blend"))
    print("WROTE glb + blend")
