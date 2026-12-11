# Brask rugged rebuild: shared modelling kit (Blender 5.x). x = forward (nose +x), y = port (+y), z = up. Metres.
import bpy, bmesh, math
from mathutils import Vector, Matrix

MATS = {}
def mat(name, col, rough=0.7, alpha=1.0):
    if name in MATS: return MATS[name]
    m = bpy.data.materials.new(name); m.use_nodes = True
    p = m.node_tree.nodes.get("Principled BSDF")
    p.inputs["Base Color"].default_value = (*col, 1); p.inputs["Roughness"].default_value = rough
    m.diffuse_color = (*col, 1)
    if alpha < 1: p.inputs["Alpha"].default_value = alpha
    MATS[name] = m; return m

def palette():
    return dict(
        hull=mat("hull", (0.62, 0.63, 0.64)), plate=mat("plate", (0.44, 0.45, 0.47)),
        dark=mat("dark", (0.22, 0.23, 0.24)), glass=mat("glass", (0.30, 0.42, 0.48), 0.1, 0.42),
        cowl=mat("cowl", (0.86, 0.86, 0.84)), orange=mat("orange", (0.85, 0.38, 0.08)),
        steel=mat("steel", (0.55, 0.56, 0.58), 0.4), frame=mat("frame", (0.78, 0.79, 0.80), 0.3))

def _obj(name, bm, m, bevel=0.0, smooth=False):
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    if m: me.materials.append(m)
    if bevel > 0:
        b = o.modifiers.new("bev", 'BEVEL'); b.width = bevel; b.segments = 2; b.limit_method = 'ANGLE'
        b.angle_limit = math.radians(25)
    for f in me.polygons: f.use_smooth = smooth
    return o

def loft(name, secs, m, bevel=0.12, cap=True, smooth=False):
    """secs: list of (x, [(y,z),...]) rings, same point count, ordered around."""
    bm = bmesh.new(); rings = []
    for x, pts in secs:
        rings.append([bm.verts.new((x, y, z)) for y, z in pts])
    n = len(rings[0])
    for a, b in zip(rings, rings[1:]):
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new((a[i], a[j], b[j], b[i]))
    if cap:
        bm.faces.new(list(reversed(rings[0]))); bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return _obj(name, bm, m, bevel, smooth)

def prof(wt, zt, ws, zs, wl, zl, wb, zb, bulge=0.0):
    """Chamfered armour section: flat top +-wt, shoulder +-ws at zs, lower side +-wl at zl, keel +-wb at zb.
    bulge pushes an extra mid-side point outward (softer, more natural flank)."""
    zm = (zs + zl) / 2; wm = max(ws, wl) + bulge
    side = [(wt, zt), (ws, zs), (wm, zm), (wl, zl), (wb, zb)]
    return side + [(-y, z) for y, z in reversed(side)]

def ring(r, z0, n=10, sy=1.0, sz=1.0, y0=0.0, rot=0.0):
    return [(y0 + r * sy * math.cos(rot + 2 * math.pi * i / n), z0 + r * sz * math.sin(rot + 2 * math.pi * i / n)) for i in range(n)]

def slab(name, outline, z0, t, m, bevel=0.1):
    """Horizontal plate: outline [(x,y)] extruded from z0 up by t."""
    bm = bmesh.new()
    vs = [bm.verts.new((x, y, z0)) for x, y in outline]
    f = bm.faces.new(vs)
    r = bmesh.ops.extrude_face_region(bm, geom=[f])
    for v in [e for e in r['geom'] if isinstance(e, bmesh.types.BMVert)]: v.co.z += t
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return _obj(name, bm, m, bevel)

def fin(name, outline_xz, y, t, m, cant=0.0, bevel=0.1, pivot_z=None):
    """Vertical plate in the x-z plane at y, thickness t, canted outward by cant degrees about its top edge."""
    bm = bmesh.new()
    vs = [bm.verts.new((x, y - t / 2, z)) for x, z in outline_xz]
    f = bm.faces.new(vs)
    r = bmesh.ops.extrude_face_region(bm, geom=[f])
    for v in [e for e in r['geom'] if isinstance(e, bmesh.types.BMVert)]: v.co.y += t
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if cant:
        pz = pivot_z if pivot_z is not None else max(z for _, z in outline_xz)
        s = 1 if y > 0 else -1
        R = Matrix.Translation((0, y, pz)) @ Matrix.Rotation(math.radians(cant) * s, 4, 'X') @ Matrix.Translation((0, -y, -pz))
        bmesh.ops.transform(bm, matrix=R, verts=bm.verts)
    return _obj(name, bm, m, bevel)

def beam(name, p1, p2, w, h, m, bevel=0.04, up=(0, 0, 1)):
    p1, p2 = Vector(p1), Vector(p2); d = p2 - p1; L = d.length
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=(L, w, h), verts=bm.verts)
    q = d.to_track_quat('X', 'Z')
    bmesh.ops.transform(bm, matrix=q.to_matrix().to_4x4(), verts=bm.verts)
    bmesh.ops.translate(bm, vec=(p1 + p2) / 2, verts=bm.verts)
    return _obj(name, bm, m, bevel)

def box(name, c, s, m, bevel=0.08):
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=s, verts=bm.verts); bmesh.ops.translate(bm, vec=c, verts=bm.verts)
    return _obj(name, bm, m, bevel)

def mirror(fn, *a, **k):
    """call fn twice, the second time with every y negated (args named y or y-containing tuples handled by caller)."""
    return fn(*a, **k)

def nacelle(name, cx, cy, cz, L, r, P, n=8, swivel=0.0):
    """Engine pod along x centred at (cx,cy,cz): faceted white armoured cowl at the front with a dark visor intake,
    exposed dark machinery aft with steel rings, then a nozzle bell (Drake: cowl + exposed guts)."""
    x0 = cx + L / 2; x1 = cx - L / 2; rot = math.pi / n
    R = lambda k, sz=0.92: ring(r * k, cz, n, 1, sz, cy, rot)
    xc = x0 - L * 0.56  # end of the white cowl
    cowl = loft(name + "_cowl", [(x0, R(0.62, 0.8)), (x0 - 0.9, R(0.92)), (x0 - 2.6, R(1.0)), (xc + 0.8, R(1.02)), (xc, R(0.96))], P['cowl'], 0.12)
    visor = beam(name + "_visor", (x0 - 0.3, cy, cz + r * 0.62), (x0 - 2.4, cy, cz + r * 0.86), r * 0.55, 0.35, P['dark'], 0.05)
    intake = loft(name + "_intake", [(x0 + 0.02, R(0.5, 0.7)), (x0 + 0.4, R(0.36, 0.6))], P['dark'], 0.0)
    core = loft(name + "_core", [(xc, R(0.84)), (x1 + 2.4, R(0.84)), (x1 + 1.6, R(0.74))], P['dark'], 0.05)
    objs = [cowl, visor, intake, core]
    for k in range(3):
        xr = xc - 0.9 - k * (xc - x1 - 3.4) / 2.5
        objs.append(loft(f"{name}_ring{k}", [(xr, R(0.93)), (xr - 0.45, R(0.93))], P['steel'], 0.03))
    objs.append(loft(name + "_bell", [(x1 + 1.7, R(0.7)), (x1 + 0.6, R(0.8)), (x1, R(0.86))], P['steel'], 0.05))
    objs.append(loft(name + "_band", [(xc + 1.9, R(1.04)), (xc + 1.4, R(1.04))], P['orange'], 0.0))
    if swivel:
        piv = Vector((cx, cy, cz))
        M = Matrix.Translation(piv) @ Matrix.Rotation(math.radians(swivel), 4, 'Y') @ Matrix.Translation(-piv)
        for o in objs: o.matrix_world = M @ o.matrix_world
    return objs

def roofplate(name, stations, z00, P, m='plate', ridge=1.1, bevel=0.1):
    """Arrowhead armour plate lofted along x: thin outer edge, raised faceted ridge in the middle.
    stations: [(x, half_width)]"""
    secs = []
    for st in stations:
        x, w = st[0], max(st[1], 0.15); z0 = st[2] if len(st) > 2 else z00
        secs.append((x, [(w, z0), (w, z0 + 0.35), (w * 0.62, z0 + 0.35 + ridge * 0.55), (w * 0.22, z0 + 0.35 + ridge),
                         (-w * 0.22, z0 + 0.35 + ridge), (-w * 0.62, z0 + 0.35 + ridge * 0.55), (-w, z0 + 0.35), (-w, z0)]))
    return loft(name, secs, P[m], bevel)

def canopy_frames(name, secs, P, every=1, w=0.16):
    """silver frame hoops on each canopy ring + spine runner (Drake 'roll-cage' canopy)."""
    out = []
    for k, (x, pts) in enumerate(secs):
        if k % every: continue
        for i in range(len(pts) - 1):
            (y1, z1), (y2, z2) = pts[i], pts[i + 1]
            out.append(beam(f"{name}_h{k}_{i}", (x, y1, z1), (x, y2, z2), w, w, P['frame'], 0.02))
    for i in range(len(secs[0][1])):
        for k in range(len(secs) - 1):
            (xa, pa), (xb, pb) = secs[k], secs[k + 1]
            if i in (0, len(pa) // 2, len(pa) - 1) or i % 2 == 0:
                out.append(beam(f"{name}_r{k}_{i}", (xa, *pa[i]), (xb, *pb[i]), w, w, P['frame'], 0.02))
    return out

def leg(name, hip, knee, foot, P, w=0.7):
    """Chunky digitigrade gear leg: thigh + shin + piston + pad."""
    beam(name + "_thigh", hip, knee, w * 1.2, w, P['dark'], 0.06)
    beam(name + "_shin", knee, (foot[0], foot[1], foot[2] + 0.45), w, w * 0.8, P['steel'], 0.05)
    mid = [(a + b) / 2 for a, b in zip(hip, knee)]
    beam(name + "_piston", mid, (foot[0] + 0.3, foot[1], foot[2] + 1.4), w * 0.35, w * 0.35, P['frame'], 0.02)
    box(name + "_pad", (foot[0], foot[1], foot[2] + 0.2), (w * 2.6, w * 2.0, 0.4), P['dark'], 0.08)

def captain(x, y, rot=0.0):
    """1.8 m stand-in figure (suit + helmet), for scale only."""
    P = palette(); s = []
    s.append(box("cap_legL", (x, y + 0.12, 0.45), (0.2, 0.18, 0.9), P['dark'], 0.05))
    s.append(box("cap_legR", (x, y - 0.12, 0.45), (0.2, 0.18, 0.9), P['dark'], 0.05))
    s.append(box("cap_torso", (x, y, 1.2), (0.32, 0.5, 0.62), P['cowl'], 0.08))
    s.append(box("cap_pack", (x - 0.22, y, 1.25), (0.16, 0.38, 0.5), P['plate'], 0.05))
    s.append(box("cap_armL", (x, y + 0.31, 1.15), (0.14, 0.13, 0.62), P['cowl'], 0.04))
    s.append(box("cap_armR", (x, y - 0.31, 1.15), (0.14, 0.13, 0.62), P['cowl'], 0.04))
    bpy.ops.mesh.primitive_uv_sphere_add(radius=0.16, location=(x, y, 1.66), segments=12, ring_count=8)
    h = bpy.context.object; h.data.materials.append(P['cowl']); s.append(h)
    return s
