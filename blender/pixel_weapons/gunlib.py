# Weapons for the pixel game (Grigor 2026-12-23: "good renders of the weapon, icon, weapon holstered, and good
# animations ... one weapon for now but eventually there will be a variety").
# Every weapon is a function in WEAPONS that builds its parts round one frame, so the hands, holsters, icons and
# sprites take a new weapon without edits:
#   +X = barrel, +Z = up, origin = middle of the grip where the palm closes; metres, real size.
# build(kind) -> dict(root, muzzle, off (support hand), mag, slide, kick) ; holster(kind) -> objects in the same frame.
import bpy, bmesh, math
from mathutils import Vector, Matrix

SPRITE = True      # sprites need plain albedo (the diffuse pass goes black on metal); close-ups turn it off


def lin(c): return tuple(pow(x, 2.2) for x in c)


def mat(name, col, rough=0.5, metal=0.0, emit=0.0, wear=None, k=0.0025):
    """painted metal / polymer; wear = the bare colour that shows on knocked edges"""
    if name in bpy.data.materials: return bpy.data.materials[name]
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree; b = nt.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value = (*lin(col), 1); b.inputs['Roughness'].default_value = rough
    b.inputs['Metallic'].default_value = 0.0 if SPRITE else metal
    if emit:
        b.inputs['Emission Color'].default_value = (*lin(col), 1); b.inputs['Emission Strength'].default_value = emit
    if wear:
        bv = nt.nodes.new('ShaderNodeBevel'); bv.inputs['Radius'].default_value = k; bv.samples = 6
        ge = nt.nodes.new('ShaderNodeNewGeometry')
        dt = nt.nodes.new('ShaderNodeVectorMath'); dt.operation = 'DOT_PRODUCT'
        nt.links.new(bv.outputs[0], dt.inputs[0]); nt.links.new(ge.outputs['Normal'], dt.inputs[1])
        no = nt.nodes.new('ShaderNodeTexNoise'); no.inputs['Scale'].default_value = 60; no.inputs['Detail'].default_value = 4
        tc = nt.nodes.new('ShaderNodeTexCoord'); nt.links.new(tc.outputs['Object'], no.inputs['Vector'])
        su = nt.nodes.new('ShaderNodeMath'); su.operation = 'SUBTRACT'; su.inputs[0].default_value = 1.0
        nt.links.new(dt.outputs['Value'], su.inputs[1])
        mu = nt.nodes.new('ShaderNodeMath'); mu.operation = 'MULTIPLY_ADD'; mu.inputs[1].default_value = 7.0
        nt.links.new(su.outputs[0], mu.inputs[0])
        n2 = nt.nodes.new('ShaderNodeMath'); n2.operation = 'MULTIPLY_ADD'; n2.inputs[1].default_value = 1.6; n2.inputs[2].default_value = -1.0
        nt.links.new(no.outputs[0], n2.inputs[0]); nt.links.new(n2.outputs[0], mu.inputs[2])
        cl = nt.nodes.new('ShaderNodeClamp'); nt.links.new(mu.outputs[0], cl.inputs[0])
        mx = nt.nodes.new('ShaderNodeMix'); mx.data_type = 'RGBA'
        mx.inputs[6].default_value = (*lin(col), 1); mx.inputs[7].default_value = (*lin(wear), 1)
        nt.links.new(cl.outputs[0], mx.inputs['Factor']); nt.links.new(mx.outputs[2], b.inputs['Base Color'])
    return m


def _fin(o, m, bev, seg=2):
    o.data.materials.append(m)
    if bev:
        b = o.modifiers.new('b', 'BEVEL'); b.width = bev; b.segments = seg; b.limit_method = 'ANGLE'; b.angle_limit = math.radians(25)
    bpy.context.collection.objects.link(o) if o.name not in bpy.context.collection.objects else None
    return o


def prof(name, pts, w, m, bev=0.0015, y=0.0):
    """a side outline (x, z) cut from a plate w wide, centred on y"""
    me = bpy.data.meshes.new(name); bm = bmesh.new()
    a = [bm.verts.new((x, y - w/2, z)) for x, z in pts]; c = [bm.verts.new((x, y + w/2, z)) for x, z in pts]
    n = len(pts); bm.faces.new(a); bm.faces.new(c[::-1])
    for i in range(n): bm.faces.new((a[i], c[i], c[(i + 1) % n], a[(i + 1) % n]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
    return _fin(bpy.data.objects.new(name, me), m, bev)


def box(name, x0, x1, z0, z1, w, m, bev=0.0012, y=0.0):
    return prof(name, [(x0, z0), (x1, z0), (x1, z1), (x0, z1)], w, m, bev, y)


def cyl(name, x0, x1, z, r, m, y=0.0, v=24, r2=None, bev=0.0006):
    me = bpy.data.meshes.new(name); bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=v, radius1=r, radius2=r if r2 is None else r2, depth=x1 - x0,
                          matrix=Matrix.Translation(((x0 + x1)/2, y, z)) @ Matrix.Rotation(math.pi/2, 4, 'Y'))
    bm.to_mesh(me); bm.free()
    o = _fin(bpy.data.objects.new(name, me), m, bev)
    if v > 12:
        for p in me.polygons: p.use_smooth = len(p.vertices) == 4
    return o


def pin(name, x, z, r, w, m, v=16):
    """a round pin / screw head across the frame"""
    me = bpy.data.meshes.new(name); bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=v, radius1=r, radius2=r, depth=w,
                          matrix=Matrix.Translation((x, 0, z)) @ Matrix.Rotation(math.pi/2, 4, 'X'))
    bm.to_mesh(me); bm.free(); return _fin(bpy.data.objects.new(name, me), m, 0.0004)


def curve(pts, n=6, closed=False):
    """a smooth path through the points (Catmull-Rom)"""
    out = []; N = len(pts)
    for i in range(N if closed else N - 1):
        g = lambda k: Vector(pts[k % N]) if closed else Vector(pts[min(max(k, 0), N - 1)])
        p0, p1, p2, p3 = g(i - 1), g(i), g(i + 1), g(i + 2)
        for j in range(n):
            t = j/n; out.append(tuple(0.5*((2*p1) + (p2 - p0)*t + (2*p0 - 5*p1 + 4*p2 - p3)*t*t + (3*p1 - p0 - 3*p2 + p3)*t**3)))
    if not closed: out.append(tuple(pts[-1]))
    return out


def guard(name, pts, m, r=0.0022, w=0.010):
    """the trigger guard: one flat strap bent along a smooth path (x, z)"""
    c = [Vector(p) for p in curve(pts, 8)]; L = []; Rr = []
    for i, p in enumerate(c):
        d = (c[min(i + 1, len(c) - 1)] - c[max(i - 1, 0)]).normalized(); n = Vector((-d.y, d.x))*r
        L.append(tuple(p + n)); Rr.append(tuple(p - n))
    return [prof(name, L + Rr[::-1], w, m, 0.0007)]


def hand_grip(name, pts, w, m, bev=0.006, n=5):
    """a grip outline rounded along its length"""
    o = prof(name, [rake(x, z) for x, z in curve(pts, n, True)], w, m, bev)
    o.modifiers['b'].angle_limit = math.radians(40); o.modifiers['b'].segments = 4
    for f in o.data.polygons: f.use_smooth = True
    return o


def ridges(name, x0, x1, z0, z1, n, w, m, h=0.0016):
    """moulded grip texture: raised bars across a grip"""
    return [prof('%s%d' % (name, i), [rake(x0, z0 + (z1 - z0)*(i + .15)/n), rake(x1, z0 + (z1 - z0)*(i + .15)/n + 0.003), rake(x1, z0 + (z1 - z0)*(i + .62)/n + 0.003), rake(x0, z0 + (z1 - z0)*(i + .62)/n)], w + h, m, 0.0005) for i in range(n)]


def rake(x, z, k=0.27): return (x + k*z, z)      # the grip leans back as it goes down


# ------------------------------------------------------------------ A: service sidearm
def kestrel_a(P):
    slide = mat('ka_slide', (0.27, 0.29, 0.31), 0.35, 0.85, wear=(0.66, 0.67, 0.68))
    frame = mat('ka_frame', (0.15, 0.155, 0.165), 0.6, wear=(0.30, 0.31, 0.32))
    grip = mat('ka_grip', (0.42, 0.34, 0.24), 0.85, wear=(0.56, 0.47, 0.34))
    dark = mat('ka_dark', (0.05, 0.05, 0.055), 0.5); org = mat('ka_org', (0.72, 0.31, 0.10), 0.6, wear=(0.36, 0.34, 0.32), k=0.004)
    lens = mat('ka_lens', (0.75, 0.88, 0.95), 0.1, emit=0.5)
    S = P['slide']; F = P['parts']
    S += [prof('slide', [(-0.052, 0.050), (0.158, 0.050), (0.166, 0.058), (0.166, 0.074), (0.158, 0.084), (0.030, 0.084), (0.018, 0.088), (-0.044, 0.088), (-0.056, 0.078)], 0.029, slide, 0.0022)]
    for i in range(6): S.append(box('ser%d' % i, -0.046 + i*0.0075, -0.0425 + i*0.0075, 0.054, 0.083, 0.0305, dark, 0.0004))
    for i in range(3): S.append(prof('port%d' % i, [(0.092 + i*0.020, 0.066), (0.104 + i*0.020, 0.066), (0.108 + i*0.020, 0.078), (0.096 + i*0.020, 0.078)], 0.0302, dark, 0.0004))
    S += [box('eject', 0.022, 0.058, 0.070, 0.0845, 0.0300, mat('ka_brl', (0.60, 0.58, 0.54), 0.25, 0.9), 0.0006),
          box('sightr', -0.048, -0.038, 0.087, 0.096, 0.018, dark), box('sightf', 0.150, 0.158, 0.083, 0.092, 0.005, org),
          box('stripe', 0.066, 0.084, 0.0525, 0.0830, 0.0300, org, 0.0003)]
    F += [cyl('bore', 0.150, 0.172, 0.069, 0.0085, mat('ka_brl', (0.6, 0.58, 0.54), 0.25, 0.9)), cyl('hole', 0.171, 0.1728, 0.069, 0.0055, dark),
          prof('frame', [(-0.050, 0.030), (-0.058, 0.044), (-0.050, 0.050), (0.150, 0.050), (0.150, 0.036), (0.062, 0.034), (0.052, 0.020), (0.030, 0.020), (0.018, 0.026)], 0.027, frame, 0.002),
          hand_grip('grip', [(-0.026, 0.040), (0.024, 0.036), (0.022, 0.010), (0.024, -0.012), (0.020, -0.036), (0.024, -0.062), (0.000, -0.064), (-0.026, -0.064), (-0.030, -0.034), (-0.022, 0.006)], 0.030, frame),
          hand_grip('panel', [(-0.016, 0.018), (0.015, 0.016), (0.0165, -0.010), (0.014, -0.050), (-0.018, -0.052), (-0.021, -0.028), (-0.016, 0.002)], 0.0330, grip, 0.003),
          prof('lamp', [(0.078, 0.016), (0.138, 0.016), (0.146, 0.022), (0.146, 0.037), (0.074, 0.037)], 0.026, frame, 0.003), cyl('lens', 0.145, 0.1485, 0.0265, 0.0088, lens),
          prof('trig', [(0.034, 0.030), (0.040, 0.030), (0.036, 0.016), (0.040, 0.005), (0.035, 0.005), (0.030, 0.016)], 0.007, org, 0.001),
          pin('p1', 0.012, 0.036, 0.0035, 0.0285, slide), pin('p2', 0.066, 0.042, 0.003, 0.0285, slide), box('catch', -0.030, -0.006, 0.042, 0.047, 0.031, slide)]
    F += guard('gd', [(0.018, 0.012), (0.026, -0.003), (0.044, -0.007), (0.060, -0.002), (0.067, 0.014), (0.068, 0.036)], frame)
    F += ridges('kn', -0.014, 0.013, -0.046, 0.010, 9, 0.0330, mat('ka_grip2', (0.34, 0.27, 0.19), 0.9))
    F += [box('rail%d' % i, 0.088 + i*0.011, 0.093 + i*0.011, 0.0340, 0.0375, 0.0275, dark, 0.0004) for i in range(5)]
    F += [box('groove', -0.046, 0.148, 0.0488, 0.0506, 0.0276, dark, 0), pin('lampscrew', 0.110, 0.0265, 0.0042, 0.0268, slide), box('lampsw', 0.068, 0.077, 0.022, 0.031, 0.020, dark)]
    S += [prof('facet', [(0.064, 0.0800), (0.156, 0.0800), (0.150, 0.0835), (0.064, 0.0835)], 0.0297, mat('ka_slide2', (0.20, 0.215, 0.235), 0.4, 0.8), 0.0004), box('mark', -0.004, 0.016, 0.060, 0.0625, 0.0296, mat('ka_mark', (0.75, 0.74, 0.70), 0.6), 0), box('mark2', -0.004, 0.009, 0.0560, 0.0575, 0.0296, mat('ka_mark', (0.75, 0.74, 0.70), 0.6), 0)]
    P['mag'] += [prof('mag', [rake(-0.022, -0.060), rake(0.021, -0.060), rake(0.024, -0.078), rake(-0.025, -0.078)], 0.028, slide, 0.002)]
    P.update(muzzle=(0.174, 0.069), off=(0.050, -0.012), top=0.09, len=(-0.058, 0.172))
    return slide, frame, grip


# ------------------------------------------------------------------ B: frontier heavy
def kestrel_b(P):
    steel = mat('kb_steel', (0.36, 0.35, 0.34), 0.35, 0.9, wear=(0.70, 0.68, 0.64))
    blue = mat('kb_blue', (0.17, 0.18, 0.21), 0.35, 0.8, wear=(0.55, 0.55, 0.55))
    wood = mat('kb_wood', (0.27, 0.155, 0.09), 0.5, wear=(0.42, 0.27, 0.16), k=0.004)
    brass = mat('kb_brass', (0.55, 0.42, 0.22), 0.4, 0.85, wear=(0.78, 0.66, 0.42)); dark = mat('kb_dark', (0.05, 0.05, 0.05), 0.5)
    S = P['slide']; F = P['parts']
    S += [prof('hammer', [(-0.052, 0.058), (-0.040, 0.060), (-0.036, 0.082), (-0.054, 0.090), (-0.062, 0.086), (-0.050, 0.076)], 0.009, steel, 0.0015)]
    F += [cyl('barrel', 0.058, 0.196, 0.070, 0.0135, blue, v=8, bev=0.0012), cyl('crown', 0.190, 0.202, 0.070, 0.0155, steel, v=8, bev=0.0015), cyl('hole', 0.2015, 0.2030, 0.070, 0.0070, dark),
          box('rib', 0.040, 0.190, 0.081, 0.089, 0.010, blue), prof('sightf', [(0.170, 0.088), (0.188, 0.088), (0.186, 0.099)], 0.004, brass, 0.0006),
          box('sightr', -0.020, -0.012, 0.090, 0.098, 0.014, dark),
          prof('frame', [(-0.046, 0.034), (-0.052, 0.052), (-0.040, 0.082), (-0.024, 0.092), (0.066, 0.092), (0.074, 0.084), (0.074, 0.044), (0.064, 0.032), (0.050, 0.024), (0.024, 0.022)], 0.024, steel, 0.003),
          cyl('drum', 0.008, 0.052, 0.062, 0.0215, blue, v=24, bev=0.002), cyl('drumband', 0.026, 0.034, 0.062, 0.0222, brass, v=24),
          cyl('under', 0.074, 0.150, 0.0475, 0.0075, steel, v=16), cyl('undercap', 0.146, 0.156, 0.0475, 0.0088, brass, v=16), box('lug', 0.092, 0.104, 0.046, 0.064, 0.010, steel),
          hand_grip('grip', [(-0.030, 0.044), (-0.004, 0.044), (0.020, 0.030), (0.017, 0.006), (0.022, -0.020), (0.022, -0.046), (0.036, -0.070), (0.010, -0.077), (-0.014, -0.078), (-0.026, -0.044), (-0.022, 0.000)], 0.032, wood, 0.008),
          prof('butt', [rake(0.036, -0.069), rake(-0.015, -0.077), rake(-0.012, -0.084), rake(0.036, -0.076)], 0.030, brass, 0.002), pin('esc', -0.004, -0.014, 0.0065, 0.0335, brass),
          prof('trig', [(0.034, 0.030), (0.040, 0.030), (0.037, 0.016), (0.043, 0.004), (0.037, 0.004), (0.031, 0.016)], 0.006, brass, 0.001),
          pin('p1', -0.024, 0.060, 0.004, 0.0255, brass), pin('p2', 0.064, 0.040, 0.0035, 0.0255, brass)]
    for i in range(6):
        a = i*math.pi/3
        F.append(cyl('flute%d' % i, 0.034, 0.0522, 0.062 + 0.0205*math.sin(a), 0.0045, dark, y=0.0205*math.cos(a), v=10, bev=0))
    F += guard('gd', [(0.016, 0.014), (0.024, -0.003), (0.042, -0.008), (0.058, -0.001), (0.064, 0.014), (0.064, 0.036)], steel, w=0.009)
    F += ridges('kn', -0.010, 0.010, -0.058, -0.020, 7, 0.0318, mat('kb_wood2', (0.20, 0.11, 0.065), 0.7), 0.0012)
    F += [box('vent%d' % i, 0.082 + i*0.022, 0.094 + i*0.022, 0.0828, 0.0868, 0.0104, dark, 0.0003) for i in range(5)]
    F += [box('window', 0.004, 0.056, 0.0385, 0.0855, 0.0250, dark, 0.003), prof('sideplate', [(-0.038, 0.044), (-0.006, 0.040), (-0.004, 0.066), (-0.020, 0.080), (-0.036, 0.074)], 0.0252, mat('kb_plate', (0.29, 0.285, 0.28), 0.45, 0.85, wear=(0.62, 0.60, 0.56)), 0.0008), pin('ps1', -0.030, 0.050, 0.0025, 0.0262, brass, 10), pin('ps2', -0.012, 0.072, 0.0025, 0.0262, brass, 10), box('latch', -0.022, -0.008, 0.054, 0.060, 0.029, blue)]
    P.update(muzzle=(0.205, 0.070), off=(0.050, -0.012), top=0.095, len=(-0.060, 0.202))
    return steel, blue, wood


# ------------------------------------------------------------------ C: field-coil pistol
def kestrel_c(P):
    shell = mat('kc_shell', (0.66, 0.655, 0.61), 0.55, wear=(0.34, 0.34, 0.34), k=0.0035)
    dark = mat('kc_dark', (0.13, 0.135, 0.15), 0.5, wear=(0.34, 0.35, 0.36)); blk = mat('kc_blk', (0.05, 0.05, 0.055), 0.5)
    cop = mat('kc_cop', (0.58, 0.33, 0.19), 0.35, 0.9, wear=(0.80, 0.54, 0.36)); glow = mat('kc_glow', (0.30, 0.72, 0.78), 0.3, emit=1.2)
    S = P['slide']; F = P['parts']
    S += [prof('rail_t', [(0.010, 0.074), (0.176, 0.074), (0.184, 0.079), (0.176, 0.090), (0.034, 0.094), (-0.050, 0.094), (-0.060, 0.082), (-0.054, 0.070), (0.000, 0.070)], 0.026, shell, 0.003)]
    F += [prof('rail_b', [(0.052, 0.034), (0.156, 0.044), (0.180, 0.050), (0.176, 0.057), (0.010, 0.057), (0.010, 0.034)], 0.024, shell, 0.003),
          cyl('bore', 0.000, 0.168, 0.0655, 0.0062, dark, v=16), cyl('hole', 0.1675, 0.169, 0.0655, 0.0040, glow, v=16),
          prof('body', [(-0.054, 0.034), (-0.062, 0.052), (-0.056, 0.072), (0.028, 0.072), (0.028, 0.030), (0.010, 0.022)], 0.028, dark, 0.004),
          box('cell', -0.036, -0.004, 0.050, 0.064, 0.0300, glow, 0.002), box('cellbar1', -0.026, -0.022, 0.048, 0.066, 0.0310, dark, 0.0005), box('cellbar2', -0.015, -0.011, 0.048, 0.066, 0.0310, dark, 0.0005),
          hand_grip('grip', [(-0.026, 0.040), (0.026, 0.036), (0.022, 0.008), (0.024, -0.010), (0.019, -0.028), (0.023, -0.046), (0.020, -0.064), (0.000, -0.068), (-0.026, -0.070), (-0.030, -0.034), (-0.022, 0.006)], 0.031, blk),
          hand_grip('panel', [(-0.018, 0.026), (0.008, 0.024), (0.010, -0.006), (0.004, -0.050), (-0.018, -0.056), (-0.022, -0.030), (-0.017, 0.004)], 0.0335, shell, 0.003),
          prof('trig', [(0.034, 0.030), (0.040, 0.030), (0.036, 0.016), (0.040, 0.004), (0.035, 0.004), (0.030, 0.016)], 0.007, cop, 0.001)]
    for i in range(6): F.append(cyl('coil%d' % i, 0.036 + i*0.020, 0.047 + i*0.020, 0.0655, 0.0102, cop, v=20, bev=0.0015))
    F += guard('gd', [(0.018, 0.012), (0.026, -0.003), (0.044, -0.006), (0.062, 0.004), (0.074, 0.020), (0.078, 0.038)], dark)
    F += ridges('kn', -0.014, 0.004, -0.046, 0.012, 9, 0.0335, dark)
    F += [box('seam%d' % i, x, x + 0.0012, z, 0.0565, 0.0246, blk, 0) for i, (x, z) in enumerate(((0.080, 0.0385), (0.128, 0.0425)))] + [pin('sc%d' % i, x, z, 0.0028, w, dark, 10) for i, (x, z, w) in enumerate(((0.066, 0.043, 0.025), (0.142, 0.050, 0.025), (0.018, 0.040, 0.0295)))]
    S += [box('sseam%d' % i, x, x + 0.0012, 0.0745, z, 0.0264, blk, 0) for i, (x, z) in enumerate(((0.040, 0.0935), (0.112, 0.0915)))] + [box('sight', -0.044, -0.030, 0.092, 0.101, 0.012, dark), box('sightf', 0.150, 0.158, 0.088, 0.096, 0.004, cop), box('sline', 0.050, 0.104, 0.0815, 0.0835, 0.0264, dark, 0), pin('ss', -0.036, 0.083, 0.0035, 0.027, dark, 12)]
    P['mag'] += [prof('mag', [rake(-0.022, -0.064), rake(0.017, -0.060), rake(0.018, -0.076), rake(-0.023, -0.080)], 0.026, cop, 0.002)]
    P.update(muzzle=(0.186, 0.0655), off=(0.052, -0.012), top=0.094, len=(-0.062, 0.184))
    return shell, dark, cop


WEAPONS = {'kestrel_a': kestrel_a, 'kestrel_b': kestrel_b, 'kestrel_c': kestrel_c}


def build(kind, prefix='gun'):
    """-> parts dict; every part is a child of P['root'] (an empty in the weapon frame)"""
    P = dict(parts=[], slide=[], mag=[])
    WEAPONS[kind](P)
    root = bpy.data.objects.new(prefix + '_root', None); bpy.context.collection.objects.link(root)
    for k in ('parts', 'slide', 'mag'):
        e = bpy.data.objects.new('%s_%s' % (prefix, k), None); bpy.context.collection.objects.link(e); e.parent = root
        for o in P[k]: o.parent = e; o.name = prefix + '_' + o.name
        P[k + '_e'] = e
    P['root'] = root
    return P


def holster(kind, P, tone='brown'):
    """a drop-leg holster for this weapon, in the weapon's own frame (barrel down it goes in; the grip stays out)"""
    lea = mat('h_' + tone, {'brown': (0.33, 0.21, 0.12), 'black': (0.11, 0.11, 0.115), 'coyote': (0.46, 0.37, 0.25)}[tone], 0.75, wear=(0.52, 0.36, 0.22) if tone == 'brown' else (0.24, 0.24, 0.24), k=0.004)
    stp = mat('h_strap', (0.10, 0.095, 0.09), 0.8); brs = mat('h_brass', (0.70, 0.56, 0.30), 0.35, 0.8)
    x1 = P['len'][1]; t = P['top']
    H = [prof('hol', [(0.012, 0.016), (0.060, 0.008), (x1 - 0.02, 0.026), (x1 + 0.012, 0.040), (x1 + 0.014, t - 0.012), (x1 - 0.004, t + 0.006), (-0.004, t + 0.008), (-0.012, 0.060)], 0.046, lea, 0.007),
         box('hol_lip', -0.012, 0.004, 0.034, t + 0.010, 0.050, lea, 0.004), box('hol_back', -0.030, x1 - 0.02, t - 0.010, t + 0.014, 0.060, lea, 0.005, 0.0),
         box('hol_strap1', 0.030, 0.046, 0.004, t + 0.012, 0.050, stp, 0.002), box('hol_strap2', x1 - 0.044, x1 - 0.028, 0.016, t + 0.010, 0.050, stp, 0.002),
         pin('hol_snap', 0.038, 0.050, 0.006, 0.053, brs)]
    return H
