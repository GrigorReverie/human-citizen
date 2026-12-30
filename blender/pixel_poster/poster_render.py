# poster figures: captain + squad, low eye-level perspective camera, sun behind (rim), soft front fill. One RGBA each.
import sys, os
SRC = open('/mnt/project-files/human-citizen/pixel-pivot/crew-looks/crew_look2.py').read().split("cam = bpy.data.objects['cam']")[0]
exec(SRC)
from mathutils import Quaternion
cam = bpy.data.objects['cam']; cam.data.type = 'PERSP'; cam.data.lens = 70; cam.data.sensor_fit = 'VERTICAL'; cam.data.sensor_height = 36
s.render.resolution_x, s.render.resolution_y, s.render.resolution_percentage = 760, 1160, 100
hid0 = {o.name: o.hide_render for o in bpy.data.objects}
for l in [o for o in bpy.data.objects if o.type == 'LIGHT']: l.hide_render = True
s.world = bpy.data.worlds.new('pw'); s.world.use_nodes = True
bg = s.world.node_tree.nodes['Background']; bg.inputs[0].default_value = (0.30, 0.24, 0.42, 1); bg.inputs[1].default_value = 0.35
def sun(n, to, col, e, ang):
    d = bpy.data.lights.new(n, 'SUN'); d.color = col; d.energy = e; d.angle = math.radians(ang)
    o = bpy.data.objects.new(n, d); s.collection.objects.link(o); o.rotation_euler = Vector(to).to_track_quat('-Z', 'Y').to_euler(); return o
piv = bpy.data.objects.new('piv', None); s.collection.objects.link(piv)
# directions in camera space (x right, y away, z up); the pivot turns them with the view
for l in (sun('rimR', (-0.75, -0.75, -0.28), (1.0, 0.50, 0.20), 22.0, 2), sun('rimL', (0.85, -0.62, -0.25), (1.0, 0.42, 0.22), 16.0, 2),
          sun('key', (0.55, 0.75, -0.55), (1.0, 0.80, 0.62), 1.5, 12)): l.parent = piv
s.view_settings.view_transform = 'Standard'
def view(az, tz=0.98, dist=5.6, h=0.75):
    a = math.radians(az); f = Vector((-math.sin(a), math.cos(a), 0))
    cam.location = Vector((0, 0, h)) - f * dist
    cam.rotation_euler = (Vector((0, 0, tz)) - cam.location).to_track_quat('-Z', 'Y').to_euler(); piv.rotation_euler = (0, 0, a)
def bend(rig, L):
    for b, ax, d in L:
        pb = rig.pose.bones[b]; pb.rotation_mode = 'QUATERNION'
        pb.rotation_quaternion = pb.rotation_quaternion @ Quaternion(Vector(ax), math.radians(d))
def strands(rig, name):
    """locks of short hair standing off the cap: longer on top and swept back, cropped at the sides"""
    h = bpy.data.objects['man_hair']; bpy.context.view_layer.update()
    ev = h.evaluated_get(bpy.context.evaluated_depsgraph_get()); em = ev.to_mesh(); M = ev.matrix_world; R3 = M.to_3x3()
    P = [(M @ q.center, (R3 @ q.normal).normalized()) for q in em.polygons]; ev.to_mesh_clear()
    zs = [q[0].z for q in P]; z1 = max(zs); z0 = min(zs); cx = sum(q[0].x for q in P) / len(P)
    hb = rig.pose.bones['head']; H = (rig.matrix_world @ hb.matrix).to_3x3(); fwd = (H @ Vector((0, 0, 1))).normalized(); up = (H @ Vector((0, 1, 0))).normalized()
    import random; rnd = random.Random(3); vs, fs = [], []
    LEN = {'Captain': (.024, .006), 'Tomas': (.022, .006), 'Sefu': (.010, .006)}.get(name, (.02, .006))
    for _ in range(4200):
        c, n = P[rnd.randrange(len(P))]
        t = max(0.0, min(1.0, ((n @ up) - .15) / .55)) if False else max(0.0, min(1.0, (n.dot(up) - .15) / .55))
        if name != 'Sefu' and t < rnd.uniform(.08, .5): continue
        L = (LEN[1] + (LEN[0] - LEN[1]) * t) * rnd.uniform(.7, 1.25); w = .0045 + .002 * t
        if name != 'Sefu' and c.z < z0 + .45 * (z1 - z0): continue
        front = max(0.0, n.dot(fwd))
        d = (n * .55 + up * (.35 + .5 * front) - fwd * (.55 * t - .5 * front * t) + Vector((rnd.uniform(-.25, .25), rnd.uniform(-.2, .2), rnd.uniform(-.1, .1)))).normalized()
        s1 = n.cross(d); s1 = (s1 if s1.length > .1 else fwd.cross(d)).normalized() * w; s2 = d.cross(s1).normalized() * w * .7
        b0 = c - n * .003; k = len(vs)
        vs += [b0 + s1, b0 + s2, b0 - s1, b0 - s2, b0 + d * L * .6 + s1 * .8, b0 + d * L * .6 + s2 * .8, b0 + d * L * .6 - s1 * .8, b0 + d * L * .6 - s2 * .8, b0 + d * L - fwd * L * .25 * t]
        for i in range(4): j = (i + 1) % 4; fs += [(k + i, k + j, k + 4 + j, k + 4 + i), (k + 4 + i, k + 4 + j, k + 8)]
    me = bpy.data.meshes.new('locks'); me.from_pydata([tuple(v) for v in vs], [], fs)
    o = bpy.data.objects.new('locks', me); s.collection.objects.link(o)
    me.materials.append(h.data.materials[0]); keep(o); mw = o.matrix_world.copy(); o.parent = rig; o.parent_type = 'BONE'; o.parent_bone = 'head'; o.matrix_world = mw
X, Y, Z = (1, 0, 0), (0, 1, 0), (0, 0, 1)
exec(open('/tmp/po/poses.py').read())
D = dict((n, (sex, fn)) for n, sex, fn in CREW)
for name in (only or list(POSE)):
    sex, fn = D.get(name, ('m', None))
    rig = mrig if sex == 'm' else wrig; body = bpy.data.objects['man' if sex == 'm' else 'woman']
    rig.animation_data.action = act
    try: rig.animation_data.action_slot = act.slots[0]
    except Exception as e: print(e)
    s.frame_set(F); made.clear(); sc = 1.0
    if fn: sc = fn(rig, body)
    else:
        for o in MEN: o.hide_render = hid0[o.name]
        for o in WOMEN: o.hide_render = True
    if name == 'Rook':
        cy = mat('r_strap', (0.50, 0.41, 0.28), 0.9)
        for k in (-1, 1):
            st = keep(box('rst%d' % k, (0.075, 0.13, 0.022), cy, 0.01)); wb(rig, st, 'spine01', (0.10 * k, -0.115, 0.045), (math.radians(52), 0, 0))
    for o in bpy.data.objects:   # hair strands instead of a smooth cap
        if o.hide_render or o.type != 'MESH' or not o.name.lower().split('.')[0].endswith('hair'): continue
        for m in o.data.materials:
            if m is None or 'strand' in m.node_tree.nodes: continue
            nt = m.node_tree; b = [n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED']
            tc = nt.nodes.new('ShaderNodeTexCoord'); mp = nt.nodes.new('ShaderNodeMapping'); mp.inputs['Scale'].default_value = (130, 22, 22)
            no = nt.nodes.new('ShaderNodeTexNoise'); no.name = 'strand'; no.inputs['Scale'].default_value = 1.0
            bu = nt.nodes.new('ShaderNodeBump'); bu.inputs['Strength'].default_value = 1.0; bu.inputs['Distance'].default_value = 0.008
            nt.links.new(tc.outputs['Object'], mp.inputs[0]); nt.links.new(mp.outputs[0], no.inputs['Vector']); nt.links.new(no.outputs[0], bu.inputs['Height'])
            for q in b: nt.links.new(bu.outputs[0], q.inputs['Normal'])
    for o in bpy.data.objects:   # cloth folds, so big plain clothes don't read as balloons
        if o.hide_render or o.type != 'MESH' or not o.data.materials: continue
        n_ = o.name.lower()
        if not any(k in n_ for k in ('suit', 'jacket', 'coat', '_pc', 'pants', 'coverall', 'shirt')): continue
        for m in o.data.materials:
            if m is None or not m.node_tree or 'folds' in m.node_tree.nodes: continue
            nt = m.node_tree; b = [n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED']
            if not b: continue
            tc = nt.nodes.new('ShaderNodeTexCoord'); mp = nt.nodes.new('ShaderNodeMapping'); mp.inputs['Scale'].default_value = (5, 5, 13); mp.inputs['Rotation'].default_value = (0.35, 0.5, 0)
            no = nt.nodes.new('ShaderNodeTexNoise'); no.name = 'folds'; no.inputs['Scale'].default_value = 1.0; no.inputs['Detail'].default_value = 3; no.inputs['Distortion'].default_value = 1.2
            bu = nt.nodes.new('ShaderNodeBump'); bu.inputs['Strength'].default_value = 1.0; bu.inputs['Distance'].default_value = 0.07
            nt.links.new(tc.outputs['Object'], mp.inputs[0]); nt.links.new(mp.outputs[0], no.inputs['Vector']); nt.links.new(no.outputs[0], bu.inputs['Height'])
            for q in b: nt.links.new(bu.outputs[0], q.inputs['Normal']); q.inputs['Roughness'].default_value = max(q.inputs['Roughness'].default_value, 0.75)
    sc = (sc,) * 3 if isinstance(sc, (int, float)) else sc
    rig.scale = sc
    az, L = POSE[name]
    rig.animation_data.action = None; bend(rig, L); bpy.context.view_layer.update()
    if sex == 'm' and not bpy.data.objects['man_hair'].hide_render: strands(rig, name)
    view(az); s.render.filepath = os.path.join(outdir, LIGHT + '_' + name + '.png'); bpy.ops.render.render(write_still=True); print('DONE', name, flush=True)
    rig.scale = (1, 1, 1)
    for o in made: bpy.data.objects.remove(o)
