# Halden clothing lab: modular pieces with real cloth draping (thread "Dress Halden's people", 2026-12-29).
# python3 lab.py outdir person[,person] [az,az]
import sys, os, math, random, time
HERE = os.path.dirname(os.path.abspath(__file__))
ARG = sys.argv[1:]; OUT = ARG[0]; WHO = ARG[1].split(','); AZL = [float(a) for a in (ARG[2] if len(ARG) > 2 else '25').split(',')]
os.environ['CREW_DEFS_ONLY'] = '1'; sys.argv = ['x', '--', '/tmp/unused_cl']
try: exec(open(HERE + '/base.py').read())
except SystemExit: pass
from mathutils import noise
os.makedirs(OUT, exist_ok=True)
DG = lambda: bpy.context.evaluated_depsgraph_get()
stat = bpy.data.collections.new('STAT'); s.collection.children.link(stat)
def freeze(o, name=None):
    """evaluated copy in world space, no modifiers"""
    me = bpy.data.meshes.new_from_object(o.evaluated_get(DG()), depsgraph=DG()); me.transform(o.evaluated_get(DG()).matrix_world)
    n = bpy.data.objects.new(name or o.name + '_st', me); n['src'] = o.name; stat.objects.link(n); return n
class P:            # one person being dressed
    pass
def start(sex, scale=1.0, skin='medium', hair=None, hairc=(0.1, 0.08, 0.07), parts=(), cols=None):
    p = P(); p.sex = sex; p.rig = mrig if sex == 'm' else wrig; p.body = bpy.data.objects['man' if sex == 'm' else 'woman']
    objs = MEN if sex == 'm' else WOMEN
    for o in MEN + WOMEN: o.hide_viewport = False
    dress(objs, tuple(parts) + (('hair',) if hair else ()), cols or {}, skin, hairc)
    p.rig.scale = (scale,) * 3 if isinstance(scale, (int, float)) else scale
    bpy.context.view_layer.update()
    p.vis = []
    for o in objs:
        if not o.hide_render:
            for m in o.modifiers:
                if m.type == 'MASK': m.show_viewport = True
            p.vis.append(freeze(o))
        o.hide_render = True
    # solid body for the cloth to rest on (feet included, no mask)
    masks = [m for m in p.body.modifiers if m.type in ('MASK', 'SUBSURF')]
    for m in masks: m.show_viewport = False
    bpy.context.view_layer.update(); p.solid = freeze(p.body, 'solid')
    for m in masks: m.show_viewport = True
    for o in MEN + WOMEN:
        if o is not p.body: o.hide_viewport = True
    p.solid.hide_render = True; p.layers = [p.solid]; p.k = p.rig.scale[2]
    return p
def J(p, bone, t=0.0):
    b = p.rig.pose.bones[bone]; return p.rig.matrix_world @ b.head.lerp(b.tail, t)
def shell(p, name, keepf, push, zmin=-1, zmax=9, smooth=3):
    """posed copy of the body surface where keepf(bone, rest co), pushed out"""
    g = garment(p.body, p.rig, name, keepf, push, None, smooth, zmin, zmax)
    for m in list(g.modifiers):
        if m.type in ('SOLIDIFY', 'SUBSURF'): g.modifiers.remove(m)
    bpy.context.view_layer.update(); o = freeze(g, name); bpy.data.objects.remove(g); o.data.materials.clear(); return o
def loops(bm):
    seen = set(); out = []
    for v0 in bm.verts:
        if not v0.is_boundary or v0 in seen: continue
        lp = [v0]; seen.add(v0); v = v0
        while True:
            nx = [e.other_vert(v) for e in v.link_edges if e.is_boundary and e.other_vert(v) not in seen]
            if not nx: break
            v = nx[0]; seen.add(v); lp.append(v)
        out.append(lp)
    return out
def extend(o, z_to, flare=1.2, step=0.025, fwd=0.0, folds=0, amp=0.0):
    """grow the lowest open edge of a shell down to z_to: a skirt, coat tail or tunic hem"""
    bm = bmesh.new(); bm.from_mesh(o.data)
    lp = min((l for l in loops(bm) if len(l) > 40), key=lambda l: sum(v.co.z for v in l) / len(l))
    z0 = sum(v.co.z for v in lp) / len(lp); c = sum((v.co for v in lp), Vector()) / len(lp)
    n = max(2, int((z0 - z_to) / step)); prev = lp
    # hull-ish even ring: angle-sorted ellipse blend so the skirt doesn't follow the crotch
    ang = [math.atan2(v.co.y - c.y, v.co.x - c.x) for v in lp]
    rx = max(abs(v.co.x - c.x) for v in lp); ry = max(abs(v.co.y - c.y) for v in lp)
    base = [v.co.copy() for v in lp]
    for i in range(1, n + 1):
        t = i / n; f = 1 + (flare - 1) * t; ring = []
        for b, a in zip(base, ang):
            e = Vector((c.x + rx * math.cos(a), c.y + ry * math.sin(a), 0)); k = min(1, t * 4)
            x = b.x * (1 - k) + e.x * k; y = b.y * (1 - k) + e.y * k
            w = 1 + (amp * math.sin(a * folds) * t if folds else 0)
            ring.append(bm.verts.new((c.x + (x - c.x) * f * w, c.y + (y - c.y) * f * w + fwd * t, b.z * (1 - k) + z0 * k + (z_to - z0) * t)))
        m = len(lp)
        for j in range(m):
            q = (prev[j], prev[(j + 1) % m], ring[(j + 1) % m], ring[j])
            try: bm.faces.new(q)
            except ValueError: pass
        prev = ring
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(o.data); bm.free(); return o
def cut(o, f):
    bm = bmesh.new(); bm.from_mesh(o.data)
    bmesh.ops.delete(bm, geom=[x for x in bm.faces if f(x.calc_center_median())], context='FACES')
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS')
    for _ in range(6):
        nw = {}
        for v in bm.verts:
            if v.is_boundary:
                nb = [e.other_vert(v) for e in v.link_edges if e.is_boundary]
                if len(nb) == 2: nw[v] = v.co * 0.4 + (nb[0].co + nb[1].co) * 0.3
        for v, c in nw.items(): v.co = c
    bm.to_mesh(o.data); bm.free(); return o
def ring_sheet(p, name, c, r0, r1, drop=0.35, n=112, shape=None, oval=(1.0, 1.0), step=0.022):
    """a flat round of cloth with a neck hole: cape, poncho, mantle, cowl. shape(a) scales the outer radius"""
    m = max(3, int((r1 - r0) / step)); vs = []; fs = []
    for i in range(m + 1):
        for j in range(n):
            a = 2 * math.pi * j / n; R = r0 + (r1 - r0) * i / m * (shape(a) if shape else 1)
            vs.append((c.x + R * math.cos(a) * oval[0], c.y + R * math.sin(a) * oval[1], c.z - (R - r0) * drop))
    for i in range(m):
        for j in range(n):
            fs.append((i * n + j, i * n + (j + 1) % n, (i + 1) * n + (j + 1) % n, (i + 1) * n + j))
    me = bpy.data.meshes.new(name); me.from_pydata(vs, [], fs); o = bpy.data.objects.new(name, me); stat.objects.link(o)
    o['inner'] = n; return o
def tube(name, pts, rad, n=40, step=0.02):
    """cloth tube along a bent line: baggy sleeve or trouser leg"""
    seg = []; L = [0]
    for a, b in zip(pts, pts[1:]): L.append(L[-1] + (b - a).length)
    m = int(L[-1] / step); vs = []; fs = []
    def at(t):
        d = t * L[-1]
        for i in range(len(pts) - 1):
            if d <= L[i + 1] or i == len(pts) - 2:
                u = (d - L[i]) / (L[i + 1] - L[i]); return pts[i].lerp(pts[i + 1], u)
    for i in range(m + 1):
        t = i / m; q = at(t); d = (at(min(1, t + .06)) - at(max(0, t - .06))).normalized()
        x = d.cross(Vector((0, 1, 0))).normalized(); y = d.cross(x).normalized(); r = rad(t)
        for j in range(n): a = 2 * math.pi * j / n; vs.append(q + x * math.cos(a) * r + y * math.sin(a) * r)
    for i in range(m):
        for j in range(n): fs.append((i * n + j, i * n + (j + 1) % n, (i + 1) * n + (j + 1) % n, (i + 1) * n + j))
    me = bpy.data.meshes.new(name); me.from_pydata([tuple(v) for v in vs], [], fs); o = bpy.data.objects.new(name, me); stat.objects.link(o); o['n'] = n; return o
def armd(p, c):
    """distance to the nearer arm's line, only outside the trunk"""
    if not hasattr(p, 'arms'):
        p.arms = [[J(p, 'upperarm01.' + k, .25), J(p, 'lowerarm01.' + k), J(p, 'wrist.' + k, .5), J(p, 'wrist.' + k, 1) + Vector((0, 0, -.12))] for k in 'LR']; p.cx = J(p, 'spine03').x
    sh = p.arms[0][0]; lim = abs(sh.x - p.cx) - .035
    if abs(c.x - p.cx) < lim: return 9
    d = 9
    for q in p.arms:
        for a, b in zip(q, q[1:]):
            u = max(0, min(1, (c - a).dot(b - a) / (b - a).length_squared)); d = min(d, (c - a.lerp(b, u)).length)
    return d
def solid(p, vox=0.016, hands=True):
    """everything worn so far as one closed solid to drape over"""
    bm = bmesh.new()
    for o in p.layers: bm.from_mesh(o.data)
    if not hands:                       # hands hang where a skirt starts: leave them out so it can't snag on them
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if armd(p, v.co) < .085], context='VERTS')
        bmesh.ops.holes_fill(bm, edges=[e for e in bm.edges if e.is_boundary], sides=0)
    me = bpy.data.meshes.new('col'); bm.to_mesh(me); bm.free(); o = bpy.data.objects.new('col', me); stat.objects.link(o)
    r = o.modifiers.new('r', 'REMESH'); r.mode = 'VOXEL'; r.voxel_size = vox; bpy.context.view_layer.update()
    c = freeze(o, 'collider'); bpy.data.objects.remove(o); c.hide_render = True
    return c
def clearof(p, o, gap=.012, reach=.11, hands=False):
    from mathutils.bvhtree import BVHTree
    c = solid(p, hands=hands); bv = BVHTree.FromObject(c, DG())
    for v in o.data.vertices:
        loc, nn, i, d = bv.find_nearest(v.co)
        if loc is not None and d < reach and (v.co - loc).dot(nn) < gap: v.co = loc + nn * gap
    bpy.data.objects.remove(c); return o
def drape(p, o, pin=None, frames=45, stiff=8, bend=0.4, mass=0.25, gap=0.008, shrink=0.0, press=0.0, hands=True, clear=True, again=False):
    """let it fall. pin(co) -> 0..1"""
    c0_ = sum((v.co for v in o.data.vertices), Vector()) / len(o.data.vertices); lim = 1.3 * max((v.co - c0_).length for v in o.data.vertices) + .12; t0 = time.time(); c = solid(p, hands=hands)
    if clear:                           # start outside whatever is worn underneath
        from mathutils.bvhtree import BVHTree
        bv = BVHTree.FromObject(c, DG())
        for v in o.data.vertices:
            loc, nn, i, d = bv.find_nearest(v.co)
            if loc is not None and d < .10 and (v.co - loc).dot(nn) < gap + .006: v.co = loc + nn * (gap + .006)
    cm = c.modifiers.new('c', 'COLLISION'); c.collision.thickness_outer = gap; c.collision.cloth_friction = 18
    cl = o.modifiers.new('cl', 'CLOTH'); q = cl.settings; q.quality = 7; q.mass = mass
    q.tension_stiffness = q.compression_stiffness = stiff; q.shear_stiffness = stiff * .5; q.bending_stiffness = bend; q.air_damping = 2
    q.tension_damping = q.compression_damping = 8; q.shrink_min = shrink
    if press: q.use_pressure = True; q.uniform_pressure_force = press
    cl.collision_settings.distance_min = 0.006; cl.collision_settings.collision_quality = 3
    if pin:
        vg = o.vertex_groups.new(name='pin')
        for v in o.data.vertices:
            w = pin(v.co)
            if w > 0: vg.add([v.index], min(1, w), 'REPLACE')
        q.vertex_group_mass = 'pin'; q.pin_stiffness = 5
    cl.point_cache.frame_start = 1; cl.point_cache.frame_end = frames + 2
    p.body.hide_viewport = True
    for f in range(1, frames + 1): s.frame_set(f)
    p.body.hide_viewport = False
    n = freeze(o, o.name + '_d'); cc = sum((v.co for v in n.data.vertices), Vector()) / len(n.data.vertices); far = max((v.co - cc).length for v in n.data.vertices)
    if far > lim:
        bpy.data.objects.remove(n)
        if not again:                  # blew up: try once more, softer and without the slack
            print('AGAIN', o.name, flush=True); o.modifiers.remove(cl); bpy.data.objects.remove(c); o.vertex_groups.clear()
            return drape(p, o, pin, frames, stiff * .4, bend * .5, mass, gap * .6, 0, 0, hands, clear, True)
        print('BLEW', o.name, round(far, 1), flush=True); o.modifiers.remove(cl); n = freeze(o, o.name + '_d')
    ms = [m for m in o.data.materials]; bpy.data.objects.remove(o); bpy.data.objects.remove(c)
    n.data.materials.clear(); print('DRAPE', n.name, len(n.data.vertices), round(time.time() - t0, 1), flush=True); return n
def wear(p, o, m, thick=0.007, sm=1, layer=True):
    for f in o.data.polygons: f.use_smooth = True
    o.data.materials.clear(); o.data.materials.append(m)
    if layer: p.layers.append(o)
    if sm: k = o.modifiers.new('s', 'SMOOTH'); k.factor = 0.5; k.iterations = sm
    so = o.modifiers.new('so', 'SOLIDIFY'); so.thickness = thick; so.offset = 0
    su = o.modifiers.new('su', 'SUBSURF'); su.levels = 0; su.render_levels = 1
    p.vis.append(o); return o
def add(p, o, layer=False, bone=None):
    """rigid thing already placed"""
    if bone: o["bone"] = bone
    p.vis.append(o)
    return o
DUST = (0.80, 0.62, 0.42)
def cloth(name, col, hem=None, hemz=None, dust=0.7, dtop=0.95, rough=0.95, weave=1.0, fade=0.16, split=None):
    """woven cloth: mottled fade, dust climbing from the ground, an optional plain hem"""
    m = bpy.data.materials.new(name); m.use_nodes = True; nt = m.node_tree; b = nt.nodes['Principled BSDF']; b.inputs['Roughness'].default_value = rough
    try: b.inputs['Sheen Weight'].default_value = 0.15
    except Exception: pass
    N = nt.nodes.new; L = nt.links.new
    geo = N('ShaderNodeAttribute'); geo.attribute_name = 'orig'; sep = N('ShaderNodeSeparateXYZ'); L(geo.outputs['Vector'], sep.inputs[0])
    def mixc(f, a, c):
        x = N('ShaderNodeMix'); x.data_type = 'RGBA'
        if hasattr(f, 'node'): L(f, x.inputs['Factor'])
        else: x.inputs['Factor'].default_value = f
        for s_, v in ((6, a), (7, c)):
            if hasattr(v, 'node'): L(v, x.inputs[s_])
            else: x.inputs[s_].default_value = (*lin(v), 1)
        return x.outputs[2]
    n1 = N('ShaderNodeTexNoise'); n1.inputs['Scale'].default_value = 5; n1.inputs['Detail'].default_value = 4; L(geo.outputs['Vector'], n1.inputs['Vector'])
    cr = N('ShaderNodeMapRange'); L(n1.outputs[0], cr.inputs[0]); cr.inputs[1].default_value = .35; cr.inputs[2].default_value = .7; cr.inputs[4].default_value = fade * 2
    out = mixc(cr.outputs[0], col, tuple(min(1, x * .8 + .2) for x in col))
    if split:                           # a second length of cloth sewn on, straight seam at x
        g = N('ShaderNodeMath'); g.operation = 'GREATER_THAN' if split[0] > 0 else 'LESS_THAN'; L(sep.outputs[0], g.inputs[0]); g.inputs[1].default_value = split[1]; out = mixc(g.outputs[0], out, split[2])
    if hem:
        g = N('ShaderNodeMath'); g.operation = 'LESS_THAN'; L(sep.outputs[2], g.inputs[0]); g.inputs[1].default_value = hemz; out = mixc(g.outputs[0], out, hem)
    d = N('ShaderNodeMapRange'); L(sep.outputs[2], d.inputs[0]); d.inputs[1].default_value = dtop; d.inputs[2].default_value = 0.05; d.inputs[3].default_value = 0; d.inputs[4].default_value = dust
    dn = N('ShaderNodeMath'); dn.operation = 'MULTIPLY'; L(d.outputs[0], dn.inputs[0]); L(n1.outputs[0], dn.inputs[1])
    d2 = N('ShaderNodeMath'); d2.operation = 'MULTIPLY'; L(dn.outputs[0], d2.inputs[0]); d2.inputs[1].default_value = 1.8; d2.use_clamp = True
    out = mixc(d2.outputs[0], out, DUST); L(out, b.inputs['Base Color'])
    n2 = N('ShaderNodeTexNoise'); n2.inputs['Scale'].default_value = 90; n2.inputs['Detail'].default_value = 2; L(geo.outputs['Vector'], n2.inputs['Vector'])
    bu = N('ShaderNodeBump'); bu.inputs['Strength'].default_value = .18 * weave; bu.inputs['Distance'].default_value = .004; L(n2.outputs[0], bu.inputs['Height']); L(bu.outputs[0], b.inputs['Normal'])
    return m
def at(p, o, bone, off, rot=(0, 0, 0), t=0.5):
    o.matrix_world = Matrix.Translation(J(p, bone, t) + Vector(off)) @ Matrix.Rotation(rot[2], 4, 'Z') @ Matrix.Rotation(rot[1], 4, 'Y') @ Matrix.Rotation(rot[0], 4, 'X')
    return add(p, o, bone=bone)
def headat(p, o, loc, rot=Matrix.Identity(4)):
    b = p.rig.pose.bones['head']; o.matrix_world = p.rig.matrix_world @ b.matrix @ Matrix.Translation(Vector(loc)) @ rot; return add(p, o, bone='head')

exec(open(HERE + '/bind.py').read())
exec(open(HERE + '/pieces.py').read())
exec(open(HERE + '/people.py').read())
cam = bpy.data.objects['cam']; cam.data.ortho_scale = 2.35
RX, RY = 400, 560; s.render.resolution_x, s.render.resolution_y = RX, RY
s.cycles.samples = int(os.environ.get('SPP', '40')); s.cycles.max_bounces = 3
s.frame_set(F)
for r_ in (mrig, wrig): r_.animation_data.action = None      # hold the pose: the cloth's frames must not move the person
for w in WHO:
    for o in list(stat.objects): bpy.data.objects.remove(o)
    t0 = time.time(); s.frame_set(F); p = PEOPLE[w](); s.frame_set(F)
    for o in MEN + WOMEN: o.hide_render = True
    for o in bpy.data.objects:
        if o.name in stat.objects and o not in p.vis: o.hide_render = True
    mark(p)
    if os.environ.get('SPR'): exec(open(HERE + '/' + os.environ.get('SPRPY', 'spr3.py')).read()); continue
    if os.environ.get('MOVED'):
        bind(p); relink(p); mv, fr = os.environ['MOVED'].split(':'); s.frame_set(rng[mv]['start'] + int(fr))
    for az in AZL:
        place(az); s.render.filepath = os.path.join(OUT, '%s_%d.png' % (w, int(az))); bpy.ops.render.render(write_still=True)
    print('DONE', w, round(time.time() - t0, 1), flush=True)
    for o in p.vis:
        try: bpy.data.objects.remove(o)
        except Exception: pass
