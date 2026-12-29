# Crew looks v2 (Grigor 12-22 23:42Z: "The crew models look too similar and have little to no flair. Please come up
# with something more detailed and interesting and implement"). Each of the seven gets their own build, cut,
# headgear, hair and kit, so they read apart as a silhouette at game size, not only by colour.
# Garments are shells of the rest body picked by the bone that moves them (they deform with the walk later), hats and
# gear sit on bones. Cloud bpy: python3 -I -c "import bpy; exec(open('crew_look2.py').read())" -- outdir [names]
import bpy, sys, os, math, json, bmesh
from mathutils import Vector, Matrix, kdtree
argv = sys.argv[sys.argv.index('--') + 1:]
outdir = argv[0]; only = argv[1].split(',') if len(argv) > 1 and argv[1] else None
os.makedirs(outdir, exist_ok=True)
bpy.ops.wm.open_mainfile(filepath=HERE + '/ref/' + os.environ.get('BASEB', 'man_r8w.blend'))
s = bpy.context.scene
for c in bpy.data.collections:
    if c.name.startswith('L'): c.hide_render = False
    if c.name in ('G_ground', 'G_console'): c.hide_render = True
for o in bpy.data.objects:
    if o.name.startswith('torch') or o.name == 'stripes': o.hide_render = True
    if 'DressMask' in getattr(o, 'modifiers', {}): o.modifiers['DressMask'].show_render = True
    for m in getattr(o, 'modifiers', []):
        if m.type == 'SUBSURF': m.render_levels = min(m.render_levels, 2)
s.render.use_freestyle = False
s.render.engine = 'CYCLES'; s.cycles.samples = int(os.environ.get('SPP', '32')); s.cycles.use_denoising = True; s.cycles.max_bounces = 3
s.render.film_transparent = True
try: s.render.image_settings.media_type = 'IMAGE'
except Exception: pass
s.render.image_settings.file_format = 'PNG'; s.render.image_settings.color_mode = 'RGBA'
rng = json.loads(s['anim_ranges'])
MOVE = os.environ.get('MOVE', 'idle'); F = rng[MOVE]['start'] + int(os.environ.get('FR', '6'))
mrig = bpy.data.objects['man_rig']
act = mrig.animation_data.action
with bpy.data.libraries.load(HERE + '/ref/woman.blend') as (src, dst):
    dst.objects = [n for n in src.objects if n.startswith('woman')]
wcol = bpy.data.collections.new('W'); s.collection.children.link(wcol)
for o in dst.objects: wcol.objects.link(o)
wrig = bpy.data.objects['woman_rig']
if wrig.animation_data is None: wrig.animation_data_create()
wrig.animation_data.action = act
try: wrig.animation_data.action_slot = mrig.animation_data.action_slot
except Exception as e: print('slot', e)
for o in wcol.objects:
    for mm in getattr(o, 'modifiers', []):
        if mm.type == 'MASK': mm.show_render = True
        if mm.type == 'SUBSURF': mm.render_levels = min(mm.render_levels, 2)
s.frame_set(F)

def lin(c): return tuple(pow(x, 2.2) for x in c)
def mat(name, col, rough=0.6, metal=0.0, emit=0.0):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value = (*lin(col), 1); b.inputs['Roughness'].default_value = rough
    b.inputs['Metallic'].default_value = metal
    if emit: b.inputs['Emission Color'].default_value = (*lin(col), 1); b.inputs['Emission Strength'].default_value = emit
    return m
def banded(name, base, bands, rough=0.6):
    """colour by world height on the rest body: bands = [(z0, z1, col)] (z in metres from the feet)"""
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree; b = nt.nodes['Principled BSDF']; b.inputs['Roughness'].default_value = rough
    at = nt.nodes.new('ShaderNodeAttribute'); at.attribute_name = 'restz'; at.attribute_type = 'GEOMETRY'
    cur = nt.nodes.new('ShaderNodeRGB'); cur.outputs[0].default_value = (*lin(base), 1); out = cur.outputs[0]
    for z0, z1, col in bands:
        g1 = nt.nodes.new('ShaderNodeMath'); g1.operation = 'GREATER_THAN'; g1.inputs[1].default_value = z0
        l1 = nt.nodes.new('ShaderNodeMath'); l1.operation = 'LESS_THAN'; l1.inputs[1].default_value = z1
        nt.links.new(at.outputs['Fac'], g1.inputs[0]); nt.links.new(at.outputs['Fac'], l1.inputs[0])
        mu = nt.nodes.new('ShaderNodeMath'); mu.operation = 'MULTIPLY'
        nt.links.new(g1.outputs[0], mu.inputs[0]); nt.links.new(l1.outputs[0], mu.inputs[1])
        c = nt.nodes.new('ShaderNodeRGB'); c.outputs[0].default_value = (*lin(col), 1)
        mx = nt.nodes.new('ShaderNodeMix'); mx.data_type = 'RGBA'
        nt.links.new(mu.outputs[0], mx.inputs['Factor']); nt.links.new(out, mx.inputs[6]); nt.links.new(c.outputs[0], mx.inputs[7])
        out = mx.outputs[2]
    nt.links.new(out, b.inputs['Base Color'])
    return m
def recolour(m, col, k=1.0):
    if m is None or not m.use_nodes: return
    nt = m.node_tree; t = lin(col)
    rgbs = [n for n in nt.nodes if n.type == 'RGB']
    b = [n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED'][0]
    lum = lambda c: 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2]
    if rgbs:
        main = max(lum(rgbs[0].outputs[0].default_value[:3]), 1e-4)
        for n in rgbs:
            r = lum(n.outputs[0].default_value[:3]) / main
            n.outputs[0].default_value = (t[0] * r * k, t[1] * r * k, t[2] * r * k, 1)
    elif not b.inputs['Base Color'].is_linked:
        b.inputs['Base Color'].default_value = (t[0] * k, t[1] * k, t[2] * k, 1)
    else:
        l = b.inputs['Base Color'].links[0]; src_ = l.from_socket
        mx = nt.nodes.new('ShaderNodeMix'); mx.data_type = 'RGBA'; mx.blend_type = 'COLOR'; mx.inputs['Factor'].default_value = 1.0
        mx.inputs[7].default_value = (*t, 1)
        nt.links.new(src_, mx.inputs[6]); nt.links.new(mx.outputs[2], b.inputs['Base Color'])
def tint(m, mul):
    nt = m.node_tree; b = [n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED'][0]
    l = b.inputs['Base Color'].links[0]; src_ = l.from_socket
    mx = nt.nodes.new('ShaderNodeMix'); mx.data_type = 'RGBA'; mx.blend_type = 'MULTIPLY'; mx.inputs['Factor'].default_value = 1.0
    mx.inputs[7].default_value = (*mul, 1)
    nt.links.new(src_, mx.inputs[6]); nt.links.new(mx.outputs[2], b.inputs['Base Color'])

TORSO = ('spine', 'breast', 'clavicle', 'shoulder01', 'pelvis', 'neck01', 'root')
UARM = ('upperarm01', 'upperarm02'); LARM = ('lowerarm01', 'lowerarm02')
THIGH = ('upperleg01', 'upperleg02'); SHIN = ('lowerleg01', 'lowerleg02')
_rest = {}
def rest_body(body):
    """the rest body voxel-remeshed (even topology), with bone weights copied, cached per body"""
    if body.name in _rest: return _rest[body.name]
    tmp = bpy.data.objects.new('tmp_rm', body.data.copy()); s.collection.objects.link(tmp)
    rm = tmp.modifiers.new('rm', 'REMESH'); rm.mode = 'VOXEL'; rm.voxel_size = 0.018
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(tmp.evaluated_get(dg), depsgraph=dg)
    bpy.data.objects.remove(tmp)
    sv = body.data.vertices; kd = kdtree.KDTree(len(sv))
    for v in sv: kd.insert(v.co, v.index)
    kd.balance()
    names = [g.name for g in body.vertex_groups]
    W = []
    for v in me.vertices:
        acc = {}
        for co, i, d in kd.find_n(v.co, 4):
            wt = 1.0 / max(d, 1e-4)
            for ge in sv[i].groups:
                acc[names[ge.group]] = acc.get(names[ge.group], 0.0) + ge.weight * wt
        tot = sum(acc.values()) or 1.0
        W.append({g: w / tot for g, w in acc.items() if w / tot > 0.01})
    _rest[body.name] = (me, W)
    return me, W
def dom(w):
    return max(w.items(), key=lambda kv: kv[1])[0] if w else ''
def garment(body, rig, name, keep, push, m, smooth=6, zmin=-1.0, zmax=9.0):
    """keep(bone, co) on the dominant deform bone of each rest vertex; inflated by push metres"""
    me0, W = rest_body(body)
    me = me0.copy()
    bm = bmesh.new(); bm.from_mesh(me); bm.verts.ensure_lookup_table()
    oil = bm.verts.layers.int.new('oi')
    bm.verts.ensure_lookup_table()
    for v in bm.verts: v[oil] = v.index
    dead = [v for v in bm.verts if not (zmin < v.co.z < zmax and keep(dom(W[v.index]).rsplit('.', 1)[0], v.co))]
    bmesh.ops.delete(bm, geom=dead, context='VERTS')
    # clean edges (Grigor 12-23 04:55Z: shirts that "not end at his shoulder", torn-looking edges): drop slivers, then
    # walk each open edge loop smooth and lay the cut hems flat on their z plane, so sleeves, necklines and hems end
    # in a clean line instead of the voxel stair the cut leaves
    for _ in range(3):
        lone = [v for v in bm.verts if v.is_boundary and sum(1 for f in v.link_faces) <= 1]
        if not lone: break
        bmesh.ops.delete(bm, geom=lone, context='VERTS')
    for _ in range(10):
        new = {}
        for v in bm.verts:
            if not v.is_boundary: continue
            nb = [e.other_vert(v) for e in v.link_edges if e.is_boundary]
            if len(nb) != 2: continue
            c = v.co * 0.4 + (nb[0].co + nb[1].co) * 0.3
            if c.z < zmin + 0.035: c.z = zmin + 0.01
            if c.z > zmax - 0.035: c.z = zmax - 0.01
            new[v] = c
        for v, c in new.items(): v.co = c
    keepidx = [v[oil] for v in bm.verts]
    bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new(name, me); s.collection.objects.link(o); o.matrix_world = body.matrix_world.copy()
    # a child of the rig, so a person's build (rig scale) fits their clothes too
    mw = o.matrix_world.copy(); o.parent = rig; o.matrix_parent_inverse = rig.matrix_world.inverted(); o.matrix_world = mw
    for vi, oi in enumerate(keepidx):
        for g, w in W[oi].items():
            vg = o.vertex_groups.get(g) or o.vertex_groups.new(name=g)
            vg.add([vi], w, 'REPLACE')
    rz = me.attributes.new('restz', 'FLOAT', 'POINT')
    for i, v in enumerate(me.vertices): rz.data[i].value = v.co.z
    for p in me.polygons: p.use_smooth = True
    a = o.modifiers.new('Armature', 'ARMATURE'); a.object = rig
    d = o.modifiers.new('Inflate', 'DISPLACE'); d.strength = push; d.mid_level = 0.0
    sm = o.modifiers.new('Loose', 'SMOOTH'); sm.factor = 0.7; sm.iterations = smooth
    so = o.modifiers.new('sol', 'SOLIDIFY'); so.thickness = 0.006; so.offset = -1.0
    sub = o.modifiers.new('Sub', 'SUBSURF'); sub.levels = 1; sub.render_levels = 1
    o.data.materials.clear(); o.data.materials.append(m)
    return o

def lb(rig, o, bone, loc, rot=Matrix.Identity(4)):
    """bone-local placement (bone y runs along the bone; on the head y = up, z = forward)"""
    b = rig.pose.bones[bone]
    o.matrix_world = rig.matrix_world @ b.matrix @ Matrix.Translation(Vector(loc)) @ rot
    mw = o.matrix_world.copy(); o.parent = rig; o.parent_type = 'BONE'; o.parent_bone = bone; o.matrix_world = mw
def wb(rig, o, bone, loc, rot=(0, 0, 0)):
    """world offset from the bone middle (x = his left, y = back, z = up; he faces -y)"""
    pb = rig.pose.bones[bone]
    p = rig.matrix_world @ pb.head.lerp(pb.tail, 0.5) + Vector(loc)
    o.matrix_world = Matrix.Translation(p) @ Matrix.Rotation(rot[0], 4, 'X') @ Matrix.Rotation(rot[1], 4, 'Y') @ Matrix.Rotation(rot[2], 4, 'Z')
    mw = o.matrix_world.copy(); o.parent = rig; o.parent_type = 'BONE'; o.parent_bone = bone; o.matrix_world = mw
def box(name, size, m, bev=0.01):
    bpy.ops.mesh.primitive_cube_add(size=1); o = bpy.context.object; o.name = name; o.scale = size
    bpy.ops.object.transform_apply(scale=True); o.data.materials.append(m)
    bv = o.modifiers.new('b', 'BEVEL'); bv.width = bev; bv.segments = 2
    return o
def cyl(name, r, d, m, v=20, r2=None):
    if r2 is None: bpy.ops.mesh.primitive_cylinder_add(radius=r, depth=d, vertices=v)
    else: bpy.ops.mesh.primitive_cone_add(radius1=r, radius2=r2, depth=d, vertices=v)
    o = bpy.context.object; o.name = name; o.data.materials.append(m); bpy.ops.object.shade_smooth(); return o
def ball(name, r, m, sc=(1, 1, 1)):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=r, segments=20, ring_count=10); o = bpy.context.object; o.name = name
    o.scale = sc; bpy.ops.object.transform_apply(scale=True); o.data.materials.append(m); bpy.ops.object.shade_smooth(); return o
def torus(name, R, r, m):
    bpy.ops.mesh.primitive_torus_add(major_radius=R, minor_radius=r, major_segments=32, minor_segments=10)
    o = bpy.context.object; o.name = name; o.data.materials.append(m); bpy.ops.object.shade_smooth(); return o
def dome(name, r, m, ycut=0.0, sc=(1, 1, 1)):
    """upper part of a sphere (y > ycut, y = up in head space), solidified"""
    bpy.ops.mesh.primitive_uv_sphere_add(radius=r, segments=48, ring_count=24); o = bpy.context.object; o.name = name
    bm = bmesh.new(); bm.from_mesh(o.data)
    g = bm.verts[:] + bm.edges[:] + bm.faces[:]
    bmesh.ops.bisect_plane(bm, geom=g, plane_co=(0, 0, ycut), plane_no=(0, 0, 1))
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.calc_center_median().z < ycut], context='FACES')
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS')
    bm.to_mesh(o.data); bm.free()
    o.scale = sc; bpy.ops.object.transform_apply(scale=True)
    o.data.materials.append(m); bpy.ops.object.shade_smooth()
    so = o.modifiers.new('sol', 'SOLIDIFY'); so.thickness = 0.01; so.offset = 1.0
    return o
UP = Matrix.Rotation(math.radians(-90), 4, 'X')     # object z (primitive axis) -> bone y (up the head)
def hair_chain(rig, name, pts, r0, r1, m, braid=False):
    out = []
    n = len(pts)
    for i, p in enumerate(pts):
        r = r0 + (r1 - r0) * i / max(n - 1, 1)
        o = ball('%s%d' % (name, i), r, m, (1.0, 1.0, 1.25)); lb(rig, o, 'head', (p[0] + (0.012 * (1 if i % 2 else -1) if braid else 0.0), p[1], p[2])); out.append(o)
    return out

DEPT = {'Flight': (0.36, 0.50, 0.72), 'Engineering': (0.74, 0.36, 0.20), 'Cargo': (0.86, 0.64, 0.18),
        'Medical': (0.30, 0.66, 0.62), 'Expedition': (0.52, 0.58, 0.30)}
SKIN = {'light': (1.06, 1.0, 0.96), 'fair': (1.12, 1.05, 1.0), 'medium': (0.86, 0.76, 0.66), 'olive': (0.9, 0.82, 0.66),
        'brown': (0.55, 0.42, 0.33), 'deep': (0.40, 0.29, 0.22)}
MEN = [o for o in bpy.data.objects if o.name.startswith('man') and o.type == 'MESH']
WOMEN = [o for o in wcol.objects if o.type == 'MESH']
base_mats = {o.name: [m for m in o.data.materials] for o in MEN + WOMEN}

def dress(objs, keep_parts, colours, skin, hair_col):
    """show only the listed clothing parts (prefix match), recoloured; body tinted, hair coloured"""
    for o in MEN + WOMEN: o.hide_render = True
    for o in objs:
        part = o.name.split('_', 1)[1] if '_' in o.name else 'body'
        if part != 'body' and not any(part.startswith(k) for k in keep_parts): continue
        o.hide_render = False
        if part == 'body':
            # the body shows wherever the new clothes don't cover it: hide only the feet (inside the boots)
            vg = o.vertex_groups.get('feetmask')
            if vg is None:
                vg = o.vertex_groups.new(name='feetmask')
                vg.add([v.index for v in o.data.vertices if v.co.z < 0.17], 1.0, 'REPLACE')
            for mm in o.modifiers:
                if mm.type == 'MASK': mm.vertex_group = 'feetmask'; mm.invert_vertex_group = True; mm.show_render = True
        o.data = o.data.copy()
        for i, m in enumerate(base_mats[o.name]):
            if m is None: continue
            m2 = m.copy(); o.data.materials[i] = m2
            if part == 'body': tint(m2, SKIN[skin])
            elif part.startswith(('hair', 'beard')): recolour(m2, hair_col)
            else:
                for k, c in colours.items():
                    if part.startswith(k): recolour(m2, c[0], c[1] if len(c) > 1 else 1.0); break

made = []
def keep(o): made.append(o); return o

def ines(rig, body):
    # pilot: slim, a fitted navy flight suit with orange shoulder yoke and arm pocket, headset round her neck,
    # aviators pushed up, short dark bob; the map case on her thigh
    dress(WOMEN, ('hair', 'boot', 'bootshaft', 'gloves'), {'boot': ((0.16, 0.15, 0.15),), 'gloves': ((0.15, 0.14, 0.13),)}, 'medium', (0.14, 0.09, 0.06))
    navy = banded('ines_suit', (0.17, 0.22, 0.34), [(1.30, 1.46, (0.86, 0.44, 0.14)), (0.93, 0.97, (0.12, 0.15, 0.24))], 0.5)
    keep(garment(body, rig, 'ines_suit', lambda b, c: b.startswith(TORSO + UARM + LARM + THIGH + SHIN), 0.02, navy, 3, zmin=0.12, zmax=1.50))
    blk = mat('i_blk', (0.08, 0.08, 0.09), 0.4); org = mat('i_org', (0.86, 0.44, 0.14), 0.5)
    t = keep(torus('headset', 0.085, 0.012, blk)); lb(rig, t, 'neck02', (0, 0.02, 0.0), UP)
    for k in (-1, 1):
        e = keep(cyl('cup%d' % k, 0.035, 0.03, blk)); lb(rig, e, 'neck02', (0.09 * k, 0.04, 0.0), Matrix.Rotation(math.radians(90), 4, 'Y'))
    for k in (-1, 1):
        g = keep(cyl('avi%d' % k, 0.026, 0.006, mat('i_gl', (0.06, 0.08, 0.10), 0.05, 0.7))); lb(rig, g, 'head', (0.033 * k, 0.12, 0.085), Matrix.Rotation(math.radians(-55), 4, 'X'))
    c = keep(box('mapcase', (0.05, 0.24, 0.30), mat('i_lth', (0.32, 0.21, 0.12), 0.7))); wb(rig, c, 'upperleg01.L', (0.11, 0.0, 0.0))
    p = keep(box('patch', (0.006, 0.07, 0.05), org)); wb(rig, p, 'upperarm01.L', (0.055, -0.01, 0.0))
    return 0.97
def tomas(rig, body):
    # engineer (Grigor 12-23 04:36Z: the tied-off coverall "looks naked from the top": jackets instead): broad, a heavy
    # rust canvas work jacket to the hip with a dark corduroy collar, brass zip and chest pockets, sleeves pushed to the
    # forearm, charcoal work trousers, welding goggles up on his head, a heavy tool belt, ginger beard
    dress(MEN, ('hair', 'beard', 'boot', 'sole', 'heel', 'tread', 'lace', 'eyelet', 'ankstrap', 'ankbuckle', 'bootshaft', 'pants', 'cargo', 'gloves'),
          {'boot': ((0.30, 0.20, 0.12),), 'pants': ((0.25, 0.24, 0.23),), 'cargo': ((0.25, 0.24, 0.23),), 'gloves': ((0.42, 0.30, 0.18),)}, 'fair', (0.62, 0.30, 0.12))
    canvas = banded('t_canvas', (0.60, 0.29, 0.15), [(0.90, 0.97, (0.42, 0.20, 0.11))], 0.85)
    keep(garment(body, rig, 'tom_jacket', lambda b, c: b.startswith(TORSO + UARM + LARM) and not b.startswith('lowerarm02'), 0.03, canvas, 3, zmin=0.90, zmax=1.60))
    cord = mat('t_cord', (0.22, 0.15, 0.10), 0.9)
    col = keep(torus('tcollar', 0.105, 0.03, cord)); col.scale = (1.2, 1.0, 0.7); lb(rig, col, 'neck02', (0, -0.03, -0.005), UP)
    brass = mat('t_brass', (0.70, 0.55, 0.28), 0.35, 0.8)
    zp = keep(box('tzip', (0.012, 0.012, 0.34), brass, 0.003)); wb(rig, zp, 'spine03', (0.0, -0.185, -0.03))
    for k in (-1, 1):
        pk = keep(box('tpk%d' % k, (0.12, 0.02, 0.12), mat('t_pk%d' % k, (0.52, 0.25, 0.13), 0.85), 0.01)); wb(rig, pk, 'spine03', (0.10 * k, -0.18, 0.04))
        fl = keep(box('tfl%d' % k, (0.125, 0.025, 0.03), cord, 0.006)); wb(rig, fl, 'spine03', (0.10 * k, -0.19, 0.10))
        ro = keep(torus('troll%d' % k, 0.05, 0.022, mat('t_roll%d' % k, (0.52, 0.25, 0.13), 0.85))); lb(rig, ro, 'lowerarm01.L' if k > 0 else 'lowerarm01.R', (0, 0.14, 0), UP @ Matrix.Rotation(math.radians(90), 4, 'X'))
    belt = mat('t_belt', (0.20, 0.14, 0.09), 0.7)
    b = keep(torus('toolbelt', 0.175, 0.018, belt)); b.scale = (1.0, 0.78, 0.7); wb(rig, b, 'spine05', (0.0, 0.0, -0.10))
    for i, (x, y, sx) in enumerate(((0.17, -0.06, 0.10), (-0.18, -0.04, 0.09), (0.16, 0.08, 0.08))):
        pu = keep(box('tp%d' % i, (0.05, sx, 0.13), belt)); wb(rig, pu, 'spine05', (x, y, -0.17))
    hm = keep(cyl('hammer', 0.012, 0.26, mat('t_wd', (0.45, 0.32, 0.18), 0.6))); wb(rig, hm, 'spine05', (-0.21, 0.03, -0.24))
    gm = mat('t_gog', (0.10, 0.10, 0.10), 0.4); gl = mat('t_gl', (0.25, 0.55, 0.45), 0.1, 0.5)
    for k in (-1, 1):
        g = keep(cyl('gog%d' % k, 0.032, 0.03, gm)); lb(rig, g, 'head', (0.038 * k, 0.135, 0.07), Matrix.Rotation(math.radians(-60), 4, 'X'))
        gg = keep(cyl('gogl%d' % k, 0.025, 0.032, gl)); lb(rig, gg, 'head', (0.038 * k, 0.135, 0.07), Matrix.Rotation(math.radians(-60), 4, 'X'))
    st = keep(torus('gstrap', 0.105, 0.008, gm)); lb(rig, st, 'head', (0, 0.125, -0.005), Matrix.Rotation(math.radians(-20), 4, 'X') @ UP)
    return (1.09, 1.09, 1.0)
def odile(rig, body):
    # loadmaster (Grigor 12-23 04:36Z: the vest outfit "don't fit well": a jacket instead): tall, a padded cargo-ochre
    # deck jacket with quilt lines up to the shoulders (04:55Z), charcoal hem band and cuffs, reflective bands round the upper arms, a high
    # charcoal collar, charcoal work trousers, a dark red knit beanie, long ash blonde braid, heavy work gloves
    dress(WOMEN, ('boot', 'bootshaft', 'gloves', 'coverall'), {'boot': ((0.22, 0.17, 0.12),), 'gloves': ((0.72, 0.58, 0.36),), 'coverall': ((0.26, 0.26, 0.27),)}, 'light', (0.80, 0.70, 0.50))
    ochre = (0.86, 0.62, 0.16); seam = (0.62, 0.43, 0.10); char = (0.22, 0.22, 0.24)
    quilt = [(z, z + 0.012, seam) for z in (1.00, 1.08, 1.16, 1.24, 1.32)] + [(0.86, 0.91, char)]
    keep(garment(body, rig, 'odi_jacket', lambda b, c: b.startswith(TORSO + UARM + LARM), 0.032, banded('o_jacket', ochre, quilt, 0.7), 3, zmin=0.86, zmax=1.47))
    refl = mat('o_refl', (0.86, 0.88, 0.90), 0.25, 0.4)
    for k in (-1, 1):
        rb = keep(cyl('oband%d' % k, 0.074, 0.035, refl, 20)); lb(rig, rb, 'upperarm02.L' if k > 0 else 'upperarm02.R', (0, 0.0, 0.0), UP)
        cf = keep(cyl('ocuff%d' % k, 0.045, 0.05, mat('o_cuff%d' % k, char, 0.8), 16)); lb(rig, cf, 'lowerarm02.L' if k > 0 else 'lowerarm02.R', (0, 0.06, 0.0), UP)
    col = keep(cyl('ocollar', 0.085, 0.07, mat('o_col', char, 0.8), 24, 0.075)); lb(rig, col, 'neck02', (0, -0.01, 0.0), UP)
    knit = mat('o_knit', (0.50, 0.15, 0.13), 0.95)
    keep(lb_ret(rig, dome('beanie', 0.112, knit, -0.03, (1.0, 1.08, 1.0)), 'head', (0, 0.10, -0.005), UP))
    cuff = keep(torus('cuff', 0.108, 0.018, knit)); lb(rig, cuff, 'head', (0, 0.085, -0.005), UP)
    hair = mat('o_hair', (0.80, 0.70, 0.50), 0.6)
    for o in hair_chain(rig, 'braid', [(0, 0.03 - 0.055 * i, -0.115 - 0.012 * i) for i in range(8)], 0.032, 0.018, hair, True): keep(o)
    return (1.0, 1.0, 1.05)
def lb_ret(rig, o, bone, loc, rot=Matrix.Identity(4)):
    lb(rig, o, bone, loc, rot); return o
def mira(rig, body):
    # field specialist: wide-brim sun hat, a checked desert scarf, olive field shirt, canteen and the white med pouch
    dress(WOMEN, ('hair', 'boot', 'bootshaft', 'jacket', 'collar', 'coverall', 'belt', 'buckle'),
          {'boot': ((0.36, 0.26, 0.16),), 'jacket': ((0.46, 0.50, 0.30), 0.9), 'collar': ((0.40, 0.44, 0.26),), 'coverall': ((0.50, 0.44, 0.34),), 'belt': ((0.30, 0.20, 0.12),)}, 'olive', (0.06, 0.05, 0.05))
    sand = mat('m_hat', (0.72, 0.62, 0.44), 0.85)
    keep(lb_ret(rig, dome('crown', 0.118, sand, 0.0, (1.0, 1.0, 0.9)), 'head', (0, 0.10, -0.005), UP))
    br = keep(cyl('brim', 0.25, 0.012, sand, 40)); lb(rig, br, 'head', (0, 0.105, -0.005), UP)
    band = keep(cyl('hband', 0.121, 0.025, mat('m_band', (0.28, 0.20, 0.12), 0.7), 40)); lb(rig, band, 'head', (0, 0.12, -0.005), UP)
    scarf = banded('m_scarf', (0.82, 0.78, 0.66), [(0.0, 9.0, (0.82, 0.78, 0.66))])
    sc = keep(torus('scarf', 0.085, 0.03, mat('m_sc', (0.80, 0.74, 0.60), 0.9))); lb(rig, sc, 'neck02', (0, 0.0, 0.0), UP)
    dr = keep(ball('drape', 0.075, mat('m_sc2', (0.66, 0.30, 0.22), 0.9), (1.4, 0.45, 1.1))); wb(rig, dr, 'spine02', (0.0, -0.12, 0.02), (0, 0, 0))
    ct = keep(cyl('canteen', 0.06, 0.14, mat('m_can', (0.30, 0.34, 0.24), 0.5, 0.3))); wb(rig, ct, 'pelvis.L', (0.15, 0.05, -0.05))
    pu = keep(box('medpouch', (0.15, 0.08, 0.12), mat('m_med', (0.88, 0.88, 0.84), 0.6))); wb(rig, pu, 'pelvis.R', (-0.12, -0.10, 0.0))
    tb = keep(box('medtab', (0.06, 0.083, 0.03), mat('m_tab', DEPT['Medical'], 0.5))); wb(rig, tb, 'pelvis.R', (-0.12, -0.103, 0.045))
    return 0.98
def sefu(rig, body):
    # medic: tall and lean, a long grey-teal field coat to the knee, white arm band, a medical backpack, round
    # glasses, short beard; combat medic training shows in the chest rig with pouches
    dress(MEN, ('hair', 'beard', 'boot', 'sole', 'heel', 'tread', 'lace', 'eyelet', 'ankstrap', 'ankbuckle', 'bootshaft', 'pants', 'cargo', 'gloves'),
          {'boot': ((0.14, 0.13, 0.13),), 'pants': ((0.22, 0.24, 0.26),), 'cargo': ((0.22, 0.24, 0.26),), 'gloves': ((0.14, 0.14, 0.14),)}, 'deep', (0.05, 0.04, 0.04))
    coat = banded('s_coat', (0.28, 0.42, 0.42), [(0.52, 0.56, (0.22, 0.34, 0.34))], 0.75)
    keep(garment(body, rig, 'sefu_coat', lambda b, c: b.startswith(TORSO + UARM + LARM + THIGH), 0.038, coat, 4, zmin=0.52, zmax=1.50))
    ab = keep(cyl('armband', 0.062, 0.07, mat('s_band', (0.94, 0.94, 0.92), 0.6))); lb(rig, ab, 'upperarm02.L', (0, 0.0, 0.0), UP)
    col = keep(torus('collar', 0.095, 0.03, mat('s_col', (0.24, 0.36, 0.36), 0.75))); lb(rig, col, 'neck02', (0, -0.01, 0.0), UP)
    pk = keep(box('medpack', (0.30, 0.14, 0.40), mat('s_pack', (0.86, 0.86, 0.82), 0.6), 0.03)); wb(rig, pk, 'spine03', (0.0, 0.17, -0.05))
    sym = keep(cyl('sym', 0.055, 0.01, mat('s_sym', DEPT['Medical'], 0.5))); wb(rig, sym, 'spine03', (0.0, 0.245, -0.03), (math.radians(90), 0, 0))
    for k in (-1, 0, 1):
        pp = keep(box('cp%d' % k, (0.07, 0.04, 0.09), mat('s_rig%d' % k, (0.30, 0.32, 0.26), 0.8))); wb(rig, pp, 'spine03', (0.08 * k, -0.17, -0.06))
    gm = mat('s_gl', (0.10, 0.10, 0.10), 0.3, 0.6)
    for k in (-1, 1):
        g = keep(torus('glass%d' % k, 0.022, 0.004, gm)); lb(rig, g, 'head', (0.034 * k, 0.065, 0.10))
    return (0.97, 0.97, 1.05)
def rook(rig, body):
    # driver-mechanic, military: stocky, shaved head under a backwards cap, coyote plate carrier with pouches over an
    # olive shirt, goggles round his neck, knee pads, the tool roll on his back
    dress(MEN, ('beard', 'boot', 'sole', 'heel', 'tread', 'lace', 'eyelet', 'ankstrap', 'ankbuckle', 'bootshaft', 'pants', 'cargo', 'shirt', 'knee', 'gloves'),
          {'boot': ((0.30, 0.24, 0.16),), 'pants': ((0.30, 0.31, 0.24),), 'cargo': ((0.30, 0.31, 0.24),), 'shirt': ((0.36, 0.38, 0.26),),
           'knee': ((0.12, 0.12, 0.11),), 'gloves': ((0.12, 0.12, 0.11),)}, 'brown', (0.05, 0.04, 0.04))
    for o in MEN:
        if o.name == 'man_beard': o.hide_render = True
    coy = mat('r_coy', (0.56, 0.46, 0.32), 0.85)
    keep(garment(body, rig, 'rook_pc', lambda b, c: b.startswith(TORSO) and not b.startswith(('shoulder', 'clavicle', 'pelvis')), 0.06, coy, 2, zmin=1.00, zmax=1.42))
    for k in (-1, 0, 1):
        pp = keep(box('rp%d' % k, (0.085, 0.05, 0.11), coy, 0.012)); wb(rig, pp, 'spine03', (0.09 * k, -0.20, -0.08))
    rd = keep(box('radio', (0.05, 0.05, 0.14), mat('r_rad', (0.12, 0.12, 0.12), 0.5))); wb(rig, rd, 'spine03', (0.17, -0.10, 0.06))
    ant = keep(cyl('rant', 0.004, 0.22, mat('r_ant', (0.08, 0.08, 0.08), 0.5))); wb(rig, ant, 'spine03', (0.18, -0.10, 0.22))
    cap = mat('r_cap', (0.30, 0.32, 0.24), 0.8)
    keep(lb_ret(rig, dome('cap', 0.112, cap, -0.01, (1.0, 0.85, 1.0)), 'head', (0, 0.095, -0.01), UP))
    bl_ = keep(box('bill', (0.15, 0.012, 0.09), cap, 0.004)); lb(rig, bl_, 'head', (0, 0.095, -0.15), Matrix.Rotation(math.radians(-8), 4, 'X'))
    gm = mat('r_gog', (0.10, 0.10, 0.10), 0.4); gl = mat('r_gl', (0.55, 0.40, 0.12), 0.1, 0.6)
    for k in (-1, 1):
        g = keep(cyl('rg%d' % k, 0.03, 0.03, gl)); lb(rig, g, 'neck02', (0.04 * k, 0.01, 0.10))
    rl = keep(cyl('toolroll', 0.055, 0.34, mat('r_roll', (0.36, 0.30, 0.20), 0.75))); wb(rig, rl, 'spine03', (0.0, 0.17, 0.14), (0, math.radians(90), 0))
    tb = keep(box('rtab', (0.04, 0.115, 0.115), mat('r_tab', DEPT['Engineering'], 0.5))); wb(rig, tb, 'spine03', (0.0, 0.17, 0.14))
    hol = keep(box('hol', (0.05, 0.10, 0.20), mat('r_hol', (0.10, 0.10, 0.09), 0.6))); wb(rig, hol, 'upperleg01.R', (-0.13, 0.0, 0.0))
    return (1.07, 1.07, 0.97)
def kaia(rig, body):
    # surveyor, military: boonie hat, long auburn ponytail, ranger-green plate carrier over a khaki shirt,
    # binoculars on her chest, survey pack with a whip antenna
    dress(WOMEN, ('boot', 'bootshaft', 'jacket', 'collar', 'coverall', 'gloves'),
          {'boot': ((0.24, 0.20, 0.15),), 'jacket': ((0.62, 0.56, 0.40), 0.9), 'collar': ((0.56, 0.50, 0.36),), 'coverall': ((0.34, 0.33, 0.28),), 'gloves': ((0.16, 0.16, 0.14),)}, 'light', (0.46, 0.20, 0.09))
    rg = mat('k_rg', (0.27, 0.31, 0.22), 0.85)
    keep(garment(body, rig, 'kaia_pc', lambda b, c: b.startswith(TORSO) and not b.startswith(('shoulder', 'clavicle', 'pelvis')), 0.052, rg, 2, zmin=1.02, zmax=1.38))
    bn = mat('k_hat', (0.42, 0.44, 0.30), 0.9)
    keep(lb_ret(rig, dome('boonie', 0.115, bn, 0.0, (1.0, 0.9, 1.0)), 'head', (0, 0.10, -0.005), UP))
    br = keep(cyl('kbrim', 0.19, 0.035, bn, 32, 0.12)); lb(rig, br, 'head', (0, 0.095, -0.005), UP)
    hair = mat('k_hair', (0.46, 0.20, 0.09), 0.6)
    for o in hair_chain(rig, 'tail', [(0, 0.06 - 0.06 * i, -0.13 - 0.02 * i) for i in range(6)], 0.03, 0.016, hair): keep(o)
    side = keep(ball('kside', 0.1, hair, (1.08, 0.6, 1.02))); lb(rig, side, 'head', (0, 0.05, -0.02))
    dk = mat('k_bin', (0.10, 0.10, 0.10), 0.4, 0.3)
    for k in (-1, 1):
        o = keep(cyl('bino%d' % k, 0.028, 0.12, dk)); wb(rig, o, 'spine02', (0.035 * k, -0.22, 0.0), (math.radians(90), 0, 0))
    pk = keep(box('kpack', (0.28, 0.15, 0.36), mat('k_pack', (0.36, 0.38, 0.28), 0.8), 0.03)); wb(rig, pk, 'spine03', (0.0, 0.17, -0.04))
    an = keep(cyl('whip', 0.004, 0.70, mat('k_ant', (0.08, 0.08, 0.08), 0.5))); wb(rig, an, 'spine03', (0.10, 0.20, 0.45), (math.radians(8), math.radians(-6), 0))
    return 1.0

CREW = [('Ines', 'w', ines), ('Tomas', 'm', tomas), ('Odile', 'w', odile), ('Mira', 'w', mira), ('Sefu', 'm', sefu), ('Rook', 'm', rook), ('Kaia', 'w', kaia)]
cam = bpy.data.objects['cam']; cam.data.type = 'ORTHO'; cam.data.ortho_scale = 2.3; cam.data.sensor_fit = 'VERTICAL'
s.render.resolution_x, s.render.resolution_y, s.render.resolution_percentage = 320, 460, 100
E = math.radians(35); ZC = 0.92 / math.cos(E)
def place(az):
    a = math.radians(az)
    fwd = Vector((-math.sin(a) * math.cos(E), math.cos(a) * math.cos(E), -math.sin(E)))
    cam.location = Vector((0, 0, ZC)) - fwd * 20; cam.rotation_euler = fwd.to_track_quat('-Z', 'Y').to_euler()
if os.environ.get('CREW_DEFS_ONLY'): raise SystemExit
AZS = [float(a) for a in os.environ.get('AZ', '20').split(',')]
for name, sex, fn in CREW:
    if only and name not in only: continue
    rig = mrig if sex == 'm' else wrig
    body = bpy.data.objects['man' if sex == 'm' else 'woman']
    made.clear()
    sc = fn(rig, body)
    sc = (sc, sc, sc) if isinstance(sc, (int, float)) else sc
    rig.scale = sc
    bpy.context.view_layer.update()
    for az in AZS:
        place(az)
        s.render.filepath = os.path.join(outdir, '%s_%d.png' % (name, int(az)))
        bpy.ops.render.render(write_still=True)
        print('CREW', name, az, flush=True)
    rig.scale = (1, 1, 1)
    for o in made: bpy.data.objects.remove(o)
    for o in list(bpy.data.objects):
        if o.name.startswith(('ines_', 'tom_', 'odi_', 'sefu_', 'rook_', 'kaia_')): bpy.data.objects.remove(o)
