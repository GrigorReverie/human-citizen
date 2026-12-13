# T-20 "Bunkhouse" round 3 -> game glb (factory livery). Groups: pod_L / pod_R (pivots on the winglet tips, turn
# about the local Y axis: 0 = nozzle aft, -90 deg = nozzle down), gear (deployed legs, hidden when up),
# ramp (side cargo door leaf, hinge along x). Blender: x nose, y left, z up. glTF: y up, z = -Blender y.
import sys, os, math
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import bpy
from mathutils import Vector, Matrix
bpy.ops.wm.read_factory_settings(use_empty=True)
import t22_ext as E
out = sys.argv[sys.argv.index("--") + 1]
h, cs, objs = E.build('factory', tilt=0.0, gear_out=1.0, ramp=0.0, ladder=False)
GEAR = ('thigh', 'shin', 'piston', 'kneej', 'hipj', 'pad', 'ankle', 'baydoor', 'noseleg', 'nosepist', 'nosej', 'npad', 'nosedoor')
sc = bpy.context.scene
def empty(name, loc):
    e = bpy.data.objects.new(name, None); sc.collection.objects.link(e); e.location = loc; return e
px, py, pz = E.POD['x'], E.POD['y'], E.POD['z']
pods = {1: empty('pod_L', (px, py, pz)), -1: empty('pod_R', (px, -py, pz))}
gear = empty('gear', (0, 0, 0))
CX0, CX1, CZ0, CZ1 = E.CARGO
ramp = empty('ramp', ((CX0 + CX1) / 2, -2.080, CZ0))
def parent(o, p):
    mw = o.matrix_world.copy(); o.parent = p; o.matrix_world = mw
for o in list(sc.objects):
    if o.type != 'MESH' or o.hide_render: continue
    if o.get('pod'):
        c = o.matrix_world.translation
        parent(o, pods[1 if c.y > 0 else -1])
    elif o.get('ramp'):
        parent(o, ramp)
    elif o.name.split('.')[0] in GEAR:
        parent(o, gear)
# drop the hidden cutter objects
for o in list(sc.objects):
    if o.type == 'MESH' and (o.hide_render or o.hide_viewport) and o.parent is None and not o.children:
        bpy.data.objects.remove(o)
bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', export_apply=True, export_yup=True,
                          export_extras=False, export_cameras=False, export_lights=False)
print("EXPORTED", out, len(sc.objects))
