# eye-level desert vista: carved height field, layered rock, low sun, distance haze in post from the depth pass
import bpy, sys, math, numpy as np
from mathutils import Vector
a = sys.argv[sys.argv.index('--') + 1:]; out, kind, W, H = a[0], a[1], int(a[2]), int(a[3])
LIT = 'dusk' if kind == 'sunset' else kind
if kind == 'sunset': kind = 'halden'
bpy.ops.wm.read_factory_settings(use_empty=True); s = bpy.context.scene
rs = np.random.RandomState(11)
SP = .62 if H > W else (1.05 if LIT == 'dusk' else .86)
N = 1500
u = np.linspace(-1, 1, N); y = np.linspace(0, 1, N)
# grid fans out with distance: x = u * (30 + y * 1.1), y from -10 to 4000 m
Yd = -12 + 4200 * y ** 2.6; Y = np.repeat(Yd[:, None], N, 1); X = u[None, :] * (26 + (Y + 12) * SP)
def vn(x, y, seed):
    xi, yi = np.floor(x).astype(np.int64), np.floor(y).astype(np.int64); fx, fy = x - xi, y - yi
    fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    def h(i, j):
        n = (i * 374761393 + j * 668265263 + seed * 982451653) & 0xffffffff
        n = ((n ^ (n >> 13)) * 1274126177) & 0xffffffff
        return ((n ^ (n >> 16)) & 0xffff) / 65535.0
    return (h(xi, yi) * (1 - fx) + h(xi + 1, yi) * fx) * (1 - fy) + (h(xi, yi + 1) * (1 - fx) + h(xi + 1, yi + 1) * fx) * fy
def fbm(x, y, o, seed): return sum(vn(x * 2 ** k, y * 2 ** k, seed + k) * .5 ** k for k in range(o)) / sum(.5 ** k for k in range(o))
Z = (fbm(X / 60, Y / 60, 5, 1) - .5) * 5 * np.clip((Y + 12) / 80, 0.05, 1) + (fbm(X / 7, Y / 7, 4, 9) - .5) * .5
def smooth(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
B = {'poster': [(-230, 640, 130, 150), (270, 760, 150, 190), (-620, 1500, 300, 330), (560, 1650, 260, 300), (60, 2700, 700, 260), (-120, 980, 34, 150), (150, 1180, 60, 120)],
     'halden': [(-190, 520, 120, 130), (330, 900, 190, 210), (-560, 1300, 260, 280), (120, 1500, 70, 230), (720, 2100, 380, 330), (-100, 2900, 800, 250)]}[kind]
top = np.zeros_like(Z)
for i, (bx, by, r, h) in enumerate(B):
    ang = np.arctan2(Y - by, X - bx); d = np.hypot(X - bx, (Y - by) / 1.0)
    rr = r * (0.72 + 0.62 * fbm(np.cos(ang) * 2.2 + 9, np.sin(ang) * 2.2 + 9, 4, 30 + i)) * (1 + .13 * (fbm(X / (r * .12), Y / (r * .12), 3, 60 + i) - .5) * 2)
    q = d / rr
    m = h * (0.42 * smooth(1.75, 1.0, q) ** 1.5 + 0.30 * smooth(1.02, .95, q) + .28 * smooth(.86, .78, q)) + h * .05 * fbm(X / 40, Y / 40, 4, 5) * (q < .9)
    top = np.maximum(top, m)
if kind == 'halden':   # the creek winding out from the front
    cx = 1 + 10 * np.sin(Y / 34) + 26 * np.sin(Y / 120 + 1) * np.clip(Y / 90, 0, 1); cw = 4 + Y * .02
    if LIT == 'dusk': cx = cx + (fbm(Y / 5, Y * 0 + np.sign(X - cx), 3, 91) - .5) * (3.2 + Y * .02)
    Z = Z * np.clip(np.abs(X - cx) / 30, .15, 1) + smooth(0, 30, np.abs(X - cx)) * 1.6 - 2.2 * smooth(cw * 1.5, cw * .8, np.abs(X - cx))
Z += top
me = bpy.data.meshes.new('land'); idx = np.arange(N * N).reshape(N, N)
f = np.stack([idx[:-1, :-1], idx[:-1, 1:], idx[1:, 1:], idx[1:, :-1]], -1).reshape(-1, 4)
me.vertices.add(N * N); me.vertices.foreach_set('co', np.stack([X, Y, Z], -1).astype(np.float32).ravel())
me.loops.add(f.size); me.loops.foreach_set('vertex_index', f.ravel().astype(np.int32)); me.polygons.add(len(f))
me.polygons.foreach_set('loop_start', np.arange(0, f.size, 4, dtype=np.int32)); me.update()
rock = smooth(3, 14, top); band = fbm(np.zeros_like(Z), Z / 9 + fbm(X / 90, Y / 90, 2, 3) * 1.2, 3, 77)
sand = np.array([.62, .36, .19]); sand2 = np.array([.50, .26, .14]); r1 = np.array([.56, .24, .13]); r2 = np.array([.78, .47, .28]); 
sc_ = fbm(X / 14, Y / 14, 5, 40)[..., None]
C = (sand * sc_ + sand2 * (1 - sc_)) * 1.05
C = C * (1 - rock[..., None]) + (r1 * (1 - band[..., None]) + r2 * band[..., None]) * rock[..., None]
gr = (smooth(.52, .62, fbm(X / 9, Y / 9, 5, 50)) * (1 - rock) * .55)[..., None]
C = C * (1 - gr) + np.array([.34, .31, .14]) * gr
if kind == 'halden':
    ban = (smooth(cw * 3.2, cw * 1.2, np.abs(X - cx)) * .8 * (1 - rock) * smooth(420, 200, Y) * (.5 + .5 * smooth(.35, .6, fbm(X / 6, Y / 6, 4, 81))))[..., None]; C = C * (1 - ban) + np.array([.25, .33, .12]) * ban
C = C ** 2.0
ca = me.color_attributes.new('col', 'FLOAT_COLOR', 'POINT'); ca.data.foreach_set('color', np.concatenate([C, np.ones_like(C[..., :1])], -1).astype(np.float32).ravel())
o = bpy.data.objects.new('land', me); s.collection.objects.link(o)
def mt(n): m = bpy.data.materials.new(n); m.use_nodes = True; return m, m.node_tree, m.node_tree.nodes['Principled BSDF']
m, nt, b = mt('land'); at = nt.nodes.new('ShaderNodeAttribute'); at.attribute_name = 'col'; nt.links.new(at.outputs['Color'], b.inputs['Base Color']); b.inputs['Roughness'].default_value = .95; me.materials.append(m)
def clump(name, col, n, blades, hgt):
    vs, fs = [], []
    for i in range(blades):
        an = rs.rand() * 6.283; r = rs.rand() * .25 * hgt; l = hgt * (.5 + rs.rand() * .6); lean = rs.rand() * .5 * hgt
        p = np.array([math.cos(an) * r, math.sin(an) * r, 0]); w = .035 * hgt; q = np.array([-math.sin(an) * w, math.cos(an) * w, 0]); t = p + np.array([math.cos(an) * lean, math.sin(an) * lean, l])
        k = len(vs); vs += [p - q, p + q, t]; fs.append((k, k + 1, k + 2))
    ms = bpy.data.meshes.new(name); ms.from_pydata(vs, [], fs); mm, _, bb = mt(name); bb.inputs['Base Color'].default_value = (*col, 1); bb.inputs['Roughness'].default_value = .9; ms.materials.append(mm); return ms
def rockm(k):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=3, radius=1); ob = bpy.context.object; ms = ob.data
    co = np.zeros(len(ms.vertices) * 3); ms.vertices.foreach_get('co', co); co = co.reshape(-1, 3)
    co *= (0.6 + .8 * fbm(co[:, :1] * 1.3 + 5 + k, co[:, 1:2] * 1.3 + co[:, 2:] + 5, 3, k))[:]; co[:, 2] *= .62; ms.vertices.foreach_set('co', co.ravel()); mm, _, bb = mt('rk'); bb.inputs['Base Color'].default_value = (.30, .10, .035, 1); ms.materials.append(mm); bpy.data.objects.remove(ob); return ms
G = [clump('g%d' % i, c, 0, 40, 1.) for i, c in enumerate([(.30, .20, .06), (.20, .17, .05), (.12, .13, .04)])]; R = [rockm(k) for k in range(4)]
def put(ms, x, yy, sz):
    j = min(N - 1, int(np.searchsorted(Yd, yy))); hw = 26 + (yy + 12) * SP; i = int(np.clip((x / hw + 1) / 2 * (N - 1), 0, N - 1))
    ob = bpy.data.objects.new('p', ms); ob.location = (x, yy, Z[j, i] - .04 * sz); ob.scale = (sz,) * 3; ob.rotation_euler = (0, 0, rs.rand() * 6.28); s.collection.objects.link(ob)
for k in range(3400):
    yy = (1 if kind == 'halden' else -1) + 330 * rs.rand() ** 1.9; x = (rs.rand() * 2 - 1) * (8 + yy * .42 * SP / .62)
    if fbm(np.array(x / 11), np.array(yy / 11), 3, 50) < .47: continue
    if kind == 'halden' and abs(x - (1 + 10 * math.sin(yy / 34) + 26 * math.sin(yy / 120 + 1) * min(1, yy / 90))) < 5 + yy * .025: continue
    put(G[rs.randint(3)], x, yy, .45 + rs.rand() * .7)
for k in range(170): yy = 6 + 420 * rs.rand() ** 1.5; put(R[rs.randint(4)], (rs.rand() * 2 - 1) * (8 + min(yy, 200) * .42), min(yy, 330), .15 + 1.6 * rs.rand() ** 4 * (1 + yy / 80))
if kind == 'halden':
    bpy.ops.mesh.primitive_plane_add(size=1); w = bpy.context.object; w.scale = (900, 900, 1); w.location = (0, 430, -.55); mm, _, bb = mt('water'); bb.inputs['Base Color'].default_value = (.10, .16, .17, 1); bb.inputs['Roughness'].default_value = .06; w.data.materials.append(mm)
if LIT == 'dusk':
    for ms_ in R:
        for q in ms_.polygons: q.use_smooth = True
SUN = {'dusk': ((-0.16, -1, -.10), (1, .50, .22), 9), 'poster': ((-0.25, -1, -.13), (1, .52, .24), 7), 'halden': ((.9, -.55, -.32), (1, .74, .46), 6)}[LIT]
d = bpy.data.lights.new('sun', 'SUN'); d.energy = SUN[2]; d.color = SUN[1]; d.angle = .02; so = bpy.data.objects.new('sun', d); so.rotation_euler = Vector(SUN[0]).to_track_quat('-Z', 'Y').to_euler(); s.collection.objects.link(so)
s.world = bpy.data.worlds.new('w'); s.world.use_nodes = True; bg = s.world.node_tree.nodes['Background']; bg.inputs[0].default_value = (.50, .42, .62, 1) if kind == 'poster' else (.45, .60, .85, 1); bg.inputs[1].default_value = .75
c = bpy.data.cameras.new('c'); co = bpy.data.objects.new('c', c); s.collection.objects.link(co); s.camera = co; c.clip_end = 9000; c.sensor_fit = 'HORIZONTAL'
if kind == 'poster': co.location = (0, -8, 3.0); c.lens = 48; c.shift_y = .30
else: co.location = (0, -9, 7.5); c.lens = 40; c.shift_y = .28
if W > H: c.lens = 27; c.shift_y = .085 if kind == 'poster' else .09
if W > H and LIT == 'dusk': c.lens = 19; c.shift_y = .062
co.rotation_euler = (math.radians(90), 0, 0)
if LIT == 'dusk':   # the sky itself, so the water mirrors it
    nt = s.world.node_tree; tc = nt.nodes.new('ShaderNodeTexCoord'); sp_ = nt.nodes.new('ShaderNodeSeparateXYZ'); cr = nt.nodes.new('ShaderNodeValToRGB')
    nt.links.new(tc.outputs['Generated'], sp_.inputs[0]); nt.links.new(sp_.outputs[2], cr.inputs[0]); nt.links.new(cr.outputs[0], bg.inputs[0]); bg.inputs[1].default_value = 1.0
    e = cr.color_ramp.elements; e[0].position = 0.0; e[0].color = (1.0, .52, .22, 1); e[1].position = .7; e[1].color = (.16, .09, .26, 1)
    for p_, c_ in ((.10, (.95, .36, .16, 1)), (.28, (.46, .15, .20, 1))): k_ = e.new(p_); k_.color = c_
s.render.engine = 'CYCLES'; s.cycles.samples = 48; s.cycles.use_denoising = True; s.cycles.max_bounces = 3; s.render.film_transparent = True; s.view_settings.view_transform = 'Standard'
s.render.resolution_x, s.render.resolution_y, s.render.resolution_percentage = W, H, 100
s.view_layers[0].use_pass_z = True
s.render.image_settings.file_format = 'PNG'; s.render.image_settings.color_mode = 'RGBA'; s.render.filepath = out + '.png'; bpy.ops.render.render(write_still=True)
# depth: a second flat render with distance as emission
for mm in bpy.data.materials:
    nt = mm.node_tree; cd = nt.nodes.new('ShaderNodeCameraData'); dv = nt.nodes.new('ShaderNodeMath'); dv.operation = 'DIVIDE'; dv.inputs[1].default_value = 4500; nt.links.new(cd.outputs['View Distance'], dv.inputs[0]); e = nt.nodes.new('ShaderNodeEmission'); nt.links.new(dv.outputs[0], e.inputs[0]); nt.links.new(e.outputs[0], nt.nodes['Material Output'].inputs[0])
s.cycles.samples = 1; s.cycles.use_denoising = False; s.view_settings.view_transform = 'Raw'; s.render.image_settings.color_depth = '16'; s.render.filepath = out + '_d.png'; bpy.ops.render.render(write_still=True)
print('LAND DONE')
