"""Brask interior parts kit: Blender helpers (geometry, materials, camera, passes)."""
import bpy, math, os, json
from mathutils import Vector, Matrix
from bpy_extras.object_utils import world_to_camera_view

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)

def sc(): return bpy.context.scene

def link(o):
    sc().collection.objects.link(o); return o

def hx(h):
    h = h.lstrip('#'); c = [int(h[i:i+2], 16) / 255 for i in (0, 2, 4)]
    return [((x + .055) / 1.055) ** 2.4 if x > .04045 else x / 12.92 for x in c] + [1]

MATS = {}
def M(name, col, rough=.6, metal=0., grime=.35, emit=None, estr=4., gcol=None):
    """Realistic material + albedo/normal/depth emitters for the paint passes."""
    if name in MATS: return MATS[name]
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree; N = nt.nodes; L = nt.links
    for n in list(N): N.remove(n)
    out = N.new('ShaderNodeOutputMaterial'); out.name = 'OUT'
    bs = N.new('ShaderNodeBsdfPrincipled'); bs.name = 'BSDF'
    bs.inputs['Roughness'].default_value = rough; bs.inputs['Metallic'].default_value = metal
    tc = N.new('ShaderNodeTexCoord')
    nz = N.new('ShaderNodeTexNoise'); nz.inputs['Scale'].default_value = 3.0; nz.inputs['Detail'].default_value = 8
    L.new(tc.outputs['Object'], nz.inputs['Vector'])
    ramp = N.new('ShaderNodeValToRGB'); ramp.color_ramp.elements[0].position = .45; ramp.color_ramp.elements[1].position = .75
    L.new(nz.outputs['Fac'], ramp.inputs['Fac'])
    gmul = N.new('ShaderNodeMath'); gmul.operation = 'MULTIPLY'; gmul.inputs[1].default_value = grime
    L.new(ramp.outputs['Color'], gmul.inputs[0])
    mix = N.new('ShaderNodeMix'); mix.data_type = 'RGBA'
    mix.inputs[6].default_value = hx(col)
    g = gcol or '#4a3c2c'; mix.inputs[7].default_value = hx(g)
    L.new(gmul.outputs[0], mix.inputs[0])
    ao = N.new('ShaderNodeAmbientOcclusion'); ao.inputs['Distance'].default_value = .12; ao.samples = 8
    aom = N.new('ShaderNodeMix'); aom.data_type = 'RGBA'; aom.blend_type = 'MULTIPLY'
    L.new(mix.outputs[2], aom.inputs[6]); aom.inputs[0].default_value = 1.0
    aor = N.new('ShaderNodeMapRange'); aor.inputs['To Min'].default_value = .55
    L.new(ao.outputs['AO'], aor.inputs['Value'])
    L.new(aor.outputs['Result'], aom.inputs[7])
    L.new(mix.outputs[2], bs.inputs['Base Color'])
    alb = N.new('ShaderNodeEmission'); alb.name = 'ALB'; L.new(aom.outputs[2], alb.inputs['Color'])
    if emit:
        bs.inputs['Emission Color'].default_value = hx(emit); bs.inputs['Emission Strength'].default_value = estr
        alb.name = 'ALB_'; alb2 = N.new('ShaderNodeEmission'); alb2.name = 'ALB'; alb2.inputs['Color'].default_value = hx(emit)
        alb2.inputs['Strength'].default_value = 1.0
        gl = N.new('ShaderNodeEmission'); gl.name = 'GLOW'; gl.inputs['Color'].default_value = hx(emit)
    geo = N.new('ShaderNodeNewGeometry')
    v1 = N.new('ShaderNodeVectorMath'); v1.operation = 'MULTIPLY_ADD'
    v1.inputs[1].default_value = (.5, .5, .5); v1.inputs[2].default_value = (.5, .5, .5)
    L.new(geo.outputs['Normal'], v1.inputs[0])
    nr = N.new('ShaderNodeEmission'); nr.name = 'NRM'; L.new(v1.outputs[0], nr.inputs['Color'])
    cd = N.new('ShaderNodeCameraData')
    dv = N.new('ShaderNodeMath'); dv.operation = 'DIVIDE'; dv.inputs[1].default_value = 100.
    L.new(cd.outputs['View Z Depth'], dv.inputs[0])
    de = N.new('ShaderNodeEmission'); de.name = 'DEP'; L.new(dv.outputs[0], de.inputs['Color'])
    L.new(bs.outputs['BSDF'], out.inputs['Surface'])
    m['emit'] = 1 if emit else 0
    MATS[name] = m; return m

def matmode(mode):
    for m in bpy.data.materials:
        if not m.use_nodes or 'OUT' not in m.node_tree.nodes: continue
        N = m.node_tree.nodes; L = m.node_tree.links; out = N['OUT']
        for l in list(out.inputs['Surface'].links): L.remove(l)
        if mode == 'beauty': src = N['BSDF'].outputs[0]
        elif mode == 'alb': src = N['ALB'].outputs[0]
        elif mode == 'nrm': src = N['NRM'].outputs[0]
        elif mode == 'dep': src = N['DEP'].outputs[0]
        elif mode == 'glow':
            if 'GLOW' in N: src = N['GLOW'].outputs[0]
            else:
                if 'BLK' not in N:
                    b = N.new('ShaderNodeEmission'); b.name = 'BLK'; b.inputs['Color'].default_value = (0, 0, 0, 1)
                src = N['BLK'].outputs[0]
        L.new(src, out.inputs['Surface'])

def _fin(o, mat, loc, rot, bevel, seg=2):
    o.location = loc
    if rot: o.rotation_euler = [math.radians(a) for a in rot]
    if mat: o.data.materials.append(mat)
    if bevel:
        b = o.modifiers.new('bv', 'BEVEL'); b.width = bevel; b.segments = seg; b.limit_method = 'ANGLE'
        b.harden_normals = False
    for p in o.data.polygons: p.use_smooth = False
    return o

def box(sx, sy, sz, loc=(0, 0, 0), mat=None, rot=None, bevel=.008, seg=2):
    me = bpy.data.meshes.new('b'); o = bpy.data.objects.new('b', me); link(o)
    import bmesh
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.0); bm.to_mesh(me); bm.free()
    me.transform(Matrix.Diagonal((sx, sy, sz, 1)))
    return _fin(o, mat, loc, rot, bevel, seg)

def cyl(r, h, loc=(0, 0, 0), mat=None, rot=None, verts=24, bevel=.004, r2=None):
    import bmesh
    me = bpy.data.meshes.new('c'); o = bpy.data.objects.new('c', me); link(o)
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=verts, radius1=r, radius2=r if r2 is None else r2, depth=h)
    bm.to_mesh(me); bm.free()
    o = _fin(o, mat, loc, rot, bevel)
    for p in o.data.polygons: p.use_smooth = True
    return o

def sph(r, loc=(0, 0, 0), mat=None, sx=1, sy=1, sz=1, seg=16):
    import bmesh
    me = bpy.data.meshes.new('s'); o = bpy.data.objects.new('s', me); link(o)
    bm = bmesh.new(); bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=seg // 2, radius=r); bm.to_mesh(me); bm.free()
    me.transform(Matrix.Diagonal((sx, sy, sz, 1)))
    o.location = loc
    if mat: me.materials.append(mat)
    for p in me.polygons: p.use_smooth = True
    return o

def tube(pts, r, mat, res=6, closed=False):
    cu = bpy.data.curves.new('t', 'CURVE'); cu.dimensions = '3D'; cu.bevel_depth = r; cu.bevel_resolution = 2
    cu.use_fill_caps = True
    sp = cu.splines.new('POLY' if res == 0 else 'BEZIER')
    if res == 0:
        sp.points.add(len(pts) - 1)
        for i, p in enumerate(pts): sp.points[i].co = (*p, 1)
    else:
        sp.bezier_points.add(len(pts) - 1)
        for i, p in enumerate(pts):
            bp = sp.bezier_points[i]; bp.co = p; bp.handle_left_type = bp.handle_right_type = 'AUTO'
    cu.resolution_u = max(res, 2)
    o = bpy.data.objects.new('t', cu); link(o); cu.materials.append(mat); return o

def torus(R, r, loc, mat, rot=None, maj=32, mn=10):
    import bmesh
    me = bpy.data.meshes.new('tor'); o = bpy.data.objects.new('tor', me); link(o)
    bm = bmesh.new()
    verts = []
    for i in range(maj):
        a = 2 * math.pi * i / maj; ring = []
        for j in range(mn):
            b = 2 * math.pi * j / mn
            ring.append(bm.verts.new(((R + r * math.cos(b)) * math.cos(a), (R + r * math.cos(b)) * math.sin(a), r * math.sin(b))))
        verts.append(ring)
    for i in range(maj):
        for j in range(mn):
            bm.faces.new((verts[i][j], verts[(i + 1) % maj][j], verts[(i + 1) % maj][(j + 1) % mn], verts[i][(j + 1) % mn]))
    bm.to_mesh(me); bm.free()
    o.location = loc
    if rot: o.rotation_euler = [math.radians(a) for a in rot]
    me.materials.append(mat)
    for p in me.polygons: p.use_smooth = True
    return o

def poly_prism(pts2d, depth, mat, loc=(0, 0, 0), rot=None, bevel=.006, axis='y'):
    """Extrude a 2D outline (x,z) by depth along y (centred)."""
    import bmesh
    me = bpy.data.meshes.new('p'); o = bpy.data.objects.new('p', me); link(o)
    bm = bmesh.new()
    f = [bm.verts.new((x, -depth / 2, z)) for x, z in pts2d]
    face = bm.faces.new(f)
    r = bmesh.ops.extrude_face_region(bm, geom=[face])
    for v in r['geom']:
        if isinstance(v, bmesh.types.BMVert): v.co.y += depth
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me); bm.free()
    return _fin(o, mat, loc, rot, bevel)

def rivets(p0, p1, n, mat, r=.009, normal='y-'):
    rot = {'y-': (90, 0, 0), 'x+': (0, 90, 0), 'z+': None, 'y+': (90, 0, 0), 'x-': (0, 90, 0)}[normal]
    for i in range(n):
        t = i / (n - 1) if n > 1 else .5
        p = [p0[k] + (p1[k] - p0[k]) * t for k in range(3)]
        cyl(r, .006, p, mat, rot, verts=8, bevel=0, r2=r * .55)

def join(objs, name='part'):
    meshes = [o for o in objs if o.type == 'MESH']
    return meshes

def grab_rail(p0, p1, mat, standoff=.07, r=.016, axis_out=(0, -1, 0)):
    """0G grab rail with two standoffs."""
    a = Vector(p0); b = Vector(p1); o = Vector(axis_out) * standoff
    tube([tuple(a), tuple(a + o), tuple(b + o), tuple(b)], r, mat, res=0)

# ---------- scene, camera, light ----------
EL, AZ = 35.0, -45.0

def setup(target, ortho, res=1600, samples=28):
    s = sc(); s.render.engine = 'CYCLES'; s.cycles.device = 'CPU'
    s.cycles.samples = samples; s.cycles.max_bounces = 4; s.cycles.diffuse_bounces = 2; s.cycles.glossy_bounces = 2
    s.cycles.use_denoising = True
    try:
        pr = bpy.context.preferences.addons['cycles'].preferences
        for kind in ('OPTIX', 'CUDA'):
            try:
                pr.compute_device_type = kind; pr.get_devices()
                gp = [d for d in pr.devices if d.type != 'CPU']
                if gp:
                    for d in pr.devices: d.use = d.type != 'CPU'
                    s.cycles.device = 'GPU'; print('GPU', kind, [d.name for d in gp]); break
            except Exception as e: print('gpu?', kind, e)
    except Exception as e: print('no gpu prefs', e)
    s.render.resolution_x = s.render.resolution_y = res; s.render.film_transparent = True
    s.render.image_settings.file_format = 'PNG'; s.render.image_settings.color_mode = 'RGBA'
    s.view_settings.view_transform = 'Standard'
    w = bpy.data.worlds.new('w'); s.world = w; w.use_nodes = True
    bg = w.node_tree.nodes['Background']; bg.inputs[0].default_value = hx('#9fb2c9'); bg.inputs[1].default_value = .75
    sun = bpy.data.lights.new('sun', 'SUN'); sun.angle = math.radians(4); sun.energy = 3.4
    sun.color = hx('#fff1dc')[:3]
    el = math.radians(48); hz = Vector((-.85, -.53, 0)).normalized()
    ts = Vector((hz.x * math.cos(el), hz.y * math.cos(el), math.sin(el)))
    so = bpy.data.objects.new('sun', sun); so.rotation_euler = ts.to_track_quat('Z', 'Y').to_euler(); link(so)
    # warm lamp fill from the right-back (warm lamps vs cool daylight)
    lp = bpy.data.lights.new('lamp', 'AREA'); lp.energy = 140; lp.size = 2.0; lp.color = hx('#ffb56b')[:3]
    lo = bpy.data.objects.new('lamp', lp); lo.location = (target[0] + 3.0, target[1] + 3.5, target[2] + 3.5)
    lo.rotation_euler = (Vector(target) - lo.location).to_track_quat('-Z', 'Y').to_euler(); link(lo)
    cd = bpy.data.cameras.new('cam'); cd.type = 'ORTHO'; cam = bpy.data.objects.new('cam', cd); link(cam); s.camera = cam
    e, az = math.radians(EL), math.radians(AZ)
    dv = Vector((math.cos(e) * math.cos(az), math.cos(e) * math.sin(az), math.sin(e)))
    cam.rotation_euler = (-dv).to_track_quat('-Z', 'Y').to_euler(); cam.location = Vector(target) + dv * 60
    cd.ortho_scale = ortho; cd.clip_end = 200
    # ground shadow catcher
    g = box(40, 40, .01, (target[0], target[1], -.005), None, bevel=0); g.name = 'GROUND'; g.is_shadow_catcher = True
    return cam

def proj(p):
    s = sc(); c = world_to_camera_view(s, s.camera, Vector(p))
    return (c.x * s.render.resolution_x, (1 - c.y) * s.render.resolution_y)

def render_all(out, info):
    s = sc(); os.makedirs(out, exist_ok=True)
    g = bpy.data.objects['GROUND']
    matmode('beauty'); s.render.filepath = out + '/beauty.png'; bpy.ops.render.render(write_still=True)
    g.hide_render = True
    for o in s.objects:
        if o.type == 'LIGHT': o.hide_render = True
    s.world.node_tree.nodes['Background'].inputs[1].default_value = 0
    s.cycles.use_denoising = False; s.cycles.max_bounces = 0
    s.cycles.samples = 6; matmode('alb'); s.render.filepath = out + '/alb.png'; bpy.ops.render.render(write_still=True)
    s.cycles.samples = 1; s.cycles.filter_width = .01
    s.view_settings.view_transform = 'Raw'; matmode('nrm'); s.render.image_settings.color_depth = '16'; s.render.filepath = out + '/nrm.png'; bpy.ops.render.render(write_still=True)
    matmode('dep'); s.render.filepath = out + '/dep.png'; bpy.ops.render.render(write_still=True)
    s.cycles.samples = 4; s.cycles.filter_width = 1.5
    if any(m.get('emit') for m in bpy.data.materials):
        s.view_settings.view_transform = 'Standard'; matmode('glow'); s.render.image_settings.color_depth = '8'; s.render.filepath = out + '/glow.png'; bpy.ops.render.render(write_still=True)
    json.dump(info, open(out + '/info.json', 'w'))
