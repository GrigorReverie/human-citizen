# T-20 "Bunkhouse" round 3 -> game glbs (factory livery), round A (2026-12-15).
#   python export_t20_v2.py -- full <out.glb>   exterior shell + uncut interior (hidden inside) + moving groups
#   python export_t20_v2.py -- cut  <out.glb>   cutaway hull + interior (roof off, near side knee-cut), no moving groups
# Blender: x nose, y left, z up. glTF: y up, z = -Blender y.
# Groups in the full glb (empties = pivots, parts parented keeping world pose):
#   pod_L / pod_R (at the pod centre: nozzle aft at 0, rotate about local Z 90 deg = nozzle down), gear, ladder,
#   ramp (hinge at the cargo sill, leaf modelled SHUT, rotate about X by +119 deg to lay it down),
#   cdoor (hinge at the aft edge of the crew door, rotate about Y by -95 deg swings it out), shell, int.
import sys, os, math
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import bpy
from mathutils import Vector, Matrix
bpy.ops.wm.read_factory_settings(use_empty=True)
import t22_ext as E, t22_int as I, t22_cut as C
MODE = sys.argv[sys.argv.index("--") + 1]; OUT = sys.argv[sys.argv.index("--") + 2]
sc = bpy.context.scene
h, cs, xobjs = E.build('factory', tilt=0.0, gear_out=1.0, ramp=0.0, ladder=True)
before = set(sc.objects)
iobjs = I.build(cs, light=False)
interior = set(o for o in sc.objects if o not in before)
GEAR = ('thigh', 'shin', 'piston', 'piston2', 'kneej', 'hipj', 'pad', 'ankle', 'baydoor', 'noseleg', 'nosepist', 'nosej', 'npad', 'nosedoor')
CDOOR = ('door_leaf', 'door_win', 'door_winr', 'door_handle')
LADDER = ('lrail', 'rung')
WINGS = ('wing', 'pivot', 'pivotcap')      # stay in view when the cutaway takes the shell away, so the pods are not left floating
def base(o): return o.name.split('.')[0]

# the cargo leaf lies shut at the sill; the toe plate (only built when fully open) is added in the shut pose
CX0, CX1, CZ0, CZ1 = E.CARGO
xc = (CX0 + CX1) / 2; W = CX1 - CX0; L = CZ1 - CZ0 - 0.04; TOE = 0.75; HY = -2.080
P = E.mats('factory')
R0 = Matrix.Translation((0, HY, CZ0))
for nm, (a, b, c), (d, e, f), k in (('toe', (xc, -0.03, L + TOE / 2 - 0.02), (W - 0.2, 0.06, TOE), 'tread'),
                                    ('toe', (xc, -0.03, L + TOE - 0.04), (W - 0.2, 0.07, 0.08), 'orange')):
    o = E.bx(nm, (a, b, c), (d, e, f), P[k], 0.005); o.matrix_basis = R0 @ o.matrix_basis; o['ramp'] = 1

def kind(o):
    if o in interior: return 'int'
    if o.get('pod'): return 'pod_L' if o.matrix_world.translation.y > 0 else 'pod_R'
    if o.get('ramp'): return 'ramp'
    if base(o) in GEAR: return 'gear'
    if base(o) in CDOOR: return 'cdoor'
    if base(o) in LADDER: return 'ladder'
    if base(o) in WINGS: return 'wings'
    return 'shell'

def to_mesh(objs):
    bpy.ops.object.select_all(action='DESELECT')
    ms = []
    for o in objs:
        if o.name not in sc.objects: continue
        if o.type in ('MESH', 'CURVE', 'FONT'):
            o.select_set(True); bpy.context.view_layer.objects.active = o
    bpy.ops.object.convert(target='MESH')
    return [o for o in sc.objects if o.type == 'MESH' and o.select_get()]

def join_by_material(objs, name):
    """one object per material (few draws in the game); glass stays apart so the rest can cast shadows"""
    objs = [o for o in objs if o.type == 'MESH' and len(o.data.vertices) > 0]
    if not objs: return []
    bpy.ops.object.select_all(action='DESELECT')
    anchor = bpy.data.objects.new(name, bpy.data.meshes.new(name)); sc.collection.objects.link(anchor)
    for o in objs: o.select_set(True)
    anchor.select_set(True); bpy.context.view_layer.objects.active = anchor
    bpy.ops.object.join()
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.mesh.separate(type='MATERIAL'); bpy.ops.object.mode_set(mode='OBJECT')
    out = [o for o in sc.objects if o.select_get()]
    for i, o in enumerate(out):
        mname = o.data.materials[0].name if o.data.materials and o.data.materials[0] else 'none'
        o.name = f"{name}_{mname}"
    return out

def empty(name, loc, rot=None):
    e = bpy.data.objects.new(name, None); sc.collection.objects.link(e); e.location = loc; return e
def parent(o, p):
    mw = o.matrix_world.copy(); o.parent = p; o.matrix_world = mw

allobjs = [o for o in list(sc.objects) if o.type in ('MESH', 'CURVE', 'FONT') and not o.hide_render]
for o in list(sc.objects):                       # hidden cutters and lamps go
    if o.type == 'LIGHT' or (o.type == 'MESH' and (o.hide_render or o.hide_viewport) and not o.children): bpy.data.objects.remove(o, do_unlink=True)

if MODE == 'cut':
    for o in list(sc.objects):
        if o.type in ('MESH', 'CURVE', 'FONT') and o not in interior and kind(o) in ('pod_L', 'pod_R', 'ramp', 'gear', 'cdoor', 'ladder', 'wings'):
            bpy.data.objects.remove(o, do_unlink=True)
    C.apply(I.KM[0]['cutface'])
    keep = []
    for o in list(sc.objects):
        if o.type not in ('MESH', 'CURVE', 'FONT') or o.hide_render: continue
        if kind(o) in ('pod_L', 'pod_R', 'ramp', 'gear', 'cdoor', 'ladder', 'wings') and o not in interior:
            bpy.data.objects.remove(o, do_unlink=True)
        else: keep.append(o)
    ms = to_mesh([o for o in sc.objects if o.type in ('MESH', 'CURVE', 'FONT') and not o.hide_render])
    join_by_material(ms, 'cut')
    for o in list(sc.objects):
        if o.hide_render or o.name.startswith('cc_'): bpy.data.objects.remove(o, do_unlink=True)
else:
    groups = {}
    for o in allobjs:
        if o.name in sc.objects: groups.setdefault(kind(o), []).append(o)
    px, py, pz = E.POD['x'], E.POD['y'], E.POD['z']
    piv = {'pod_L': empty('pod_L', (px, py, pz)), 'pod_R': empty('pod_R', (px, -py, pz)),
           'gear': empty('gear', (0, 0, 0)), 'ladder': empty('ladder', (0, 0, 0)),
           'wings': empty('wings', (0, 0, 0)), 'ramp': empty('ramp', (xc, HY, CZ0)), 'cdoor': empty('cdoor', (E.CREW[0], -2.12, 0.0))}
    for k, lst in groups.items():
        if k in piv:
            ms = to_mesh(lst)
            for o in ms: parent(o, piv[k])
    for k in ('shell', 'int'):
        ms = to_mesh(groups.get(k, []))
        res = join_by_material(ms, k)
        g = empty(k, (0, 0, 0))
        for o in res: parent(o, g)
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', export_apply=True, export_yup=True,
                          export_extras=False, export_cameras=False, export_lights=False)
print("EXPORTED", MODE, OUT, len([o for o in sc.objects if o.type == 'MESH']), os.path.getsize(OUT))
