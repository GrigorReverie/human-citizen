# Brask T-20 "Bunkhouse" round 1 renders in the locked "Painted + thin lines" look, from the landing camera.
# blender -b -P t22_render.py -- <shot> [res] [gpu]      (cloud: python t22_render.py -- <shot> [res])
# shots: ext_factory ext_longroad cut_factory hover_factory mech_ramp0 mech_ramp1 mech_tilt0 mech_tilt1 side_factory
import sys, os, math, time
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
for _pl in (os.path.join(HERE, "pylib"), r"C:\______CLAUDE______\captain\pylib", r"C:\______CLAUDE______\brask-r10\pylib"):
    if os.path.isdir(_pl): sys.path.append(_pl)
argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
SHOT = argv[0] if argv else "ext_factory"
RES = int(argv[1]) if len(argv) > 1 and argv[1].isdigit() else 1600
GPU = "gpu" in argv
OUT = os.path.join(HERE, "..", "out"); os.makedirs(OUT, exist_ok=True)
import bpy
from mathutils import Vector, Matrix
bpy.ops.wm.read_factory_settings(use_empty=True)
import t22_ext as E, t22_int as I, t22_cut as C, paint_look as PL, rkit
t0 = time.time()
sc = bpy.context.scene
sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.cycles.samples = 28
if GPU:
    try:
        pr = bpy.context.preferences.addons["cycles"].preferences; pr.compute_device_type = 'OPTIX'; pr.get_devices()
        for d in pr.devices: d.use = (d.type == 'OPTIX')
        sc.cycles.device = 'GPU'; sc.cycles.samples = 64
    except Exception as e: print("GPU setup failed", e, flush=True)
sc.cycles.use_denoising = True; sc.cycles.max_bounces = 4
world = bpy.data.worlds.new("w"); sc.world = world; world.use_nodes = True
sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", 'SUN')); sc.collection.objects.link(sun)
cd = bpy.data.cameras.new("cam"); cd.type = 'ORTHO'; cd.clip_end = 600
cam = bpy.data.objects.new("cam", cd); sc.collection.objects.link(cam); sc.camera = cam
coll = bpy.data.collections.new("noink"); sc.collection.children.link(coll)
GROUND = PL.ground(coll)
GC = (-math.cos(math.radians(35)) * math.cos(math.radians(45)), -math.cos(math.radians(35)) * math.sin(math.radians(45)), math.sin(math.radians(35)))

liv = 'longroad' if 'longroad' in SHOT else 'factory'
PL.WEAR[0] = E.LIVERIES[liv]['wear']
tilt, gear_out, ramp, lift, ladder = 0.0, 1.0, 1.0, 0.0, True
if SHOT.startswith('hover'): tilt, gear_out, ramp, lift, ladder = 1.0, 0.0, 0.0, 3.2, False
if SHOT == 'mech_ramp0': ramp = 0.0
if SHOT == 'mech_ramp5': ramp = 0.5
if SHOT == 'mech_tilt5': tilt = 0.5
if SHOT == 'mech_tilt1': tilt = 1.0

h, cs, xobjs = E.build(liv, tilt=tilt, gear_out=gear_out, ramp=ramp, ladder=ladder)
I.build(cs)
print("built", round(time.time() - t0, 1), I.report(), flush=True)

def captain(x, y, z=0.0, rot=0.0):
    os_ = rkit.captain(x, y, rot)
    for o in os_: o.location.z += z; o['cap'] = 1
    return os_
if SHOT.startswith('cut'):
    C.apply(I.KM[0]['cutface'])
    captain(2.6, -0.2, E.FLOOR); captain(-3.8, -0.7, E.FLOOR); captain(4.6, -0.8, E.FLOOR)
    print("cut", round(time.time() - t0, 1), flush=True)
elif SHOT.startswith('side') or SHOT.startswith('front'):
    captain(-9.6, -1.0) if SHOT.startswith('side') else captain(0.0, 5.6)
elif not SHOT.startswith('hover'):
    captain(-1.5, -4.7); captain(3.9, -3.3)
else:
    captain(-4.0, -6.2); captain(1.5, -5.6)

if lift:
    for o in sc.objects:
        if o.name in ('sun', 'cam') or o in GROUND or o.users_collection[0] == coll: continue
        if o.parent is None and not o.get('cap'): o.location.z += lift
# decals carry no ink lines
for o in list(sc.objects):
    if o.get('decal'):
        for c in o.users_collection: c.objects.unlink(o)
        coll.objects.link(o)

HOLD = bpy.data.materials.new("holdout_all"); HOLD.use_nodes = True
_hn = HOLD.node_tree; [_hn.nodes.remove(n) for n in list(_hn.nodes) if n.type == 'BSDF_PRINCIPLED']
_hn.links.new(_hn.nodes.new("ShaderNodeHoldout").outputs[0], _hn.nodes["Material Output"].inputs[0])

def shoot(path, d, tgt, osz, rx, ry):
    d = Vector(d).normalized(); tgt = Vector(tgt)
    cam.location = tgt + d * 200; cd.ortho_scale = osz
    cam.rotation_euler = (-d).to_track_quat('-Z', 'Y').to_euler()
    sc.render.resolution_x, sc.render.resolution_y = rx, ry
    sc.render.line_thickness = 0.55 + 0.55 * rx / 1000
    bpy.context.view_layer.update(); exr = path[:-4] + ".exr"; lexr = path[:-4] + "_ln.exr"
    sc.render.use_freestyle = False; sc.render.filepath = exr; bpy.ops.render.render(write_still=True)
    vl = sc.view_layers[0]; keep = (sc.cycles.samples, sc.cycles.use_denoising, sc.render.film_transparent)
    sc.cycles.samples, sc.cycles.use_denoising, sc.render.film_transparent = 1, False, True
    vl.material_override = HOLD; sc.render.use_freestyle = True; sc.render.filepath = lexr
    for o in GROUND: o.hide_render = True
    bpy.ops.render.render(write_still=True)
    for o in GROUND: o.hide_render = False
    vl.material_override = None; sc.cycles.samples, sc.cycles.use_denoising, sc.render.film_transparent = keep
    PL.post(exr, path, max(1, round(rx / 600)), keep_alpha=False, lines_exr=lexr)
    os.remove(exr); os.remove(lexr)
    print("shot", path, round(time.time() - t0, 1), flush=True)

PL.apply(sc, sun, coll, RES)
sc.view_layers[0].freestyle_settings.crease_angle = math.radians(128)
rx, ry = RES, int(RES * 0.70)
if SHOT.startswith('cut'):
    shoot(f"{OUT}/T20_{SHOT}.png", GC, (0.0, 0.0, 2.0), 18.5, rx, ry)
elif SHOT.startswith('hover'):
    shoot(f"{OUT}/T20_{SHOT}.png", GC, (0.0, 0.0, 4.4), 21, rx, ry)
elif SHOT.startswith('mech_ramp'):
    shoot(f"{OUT}/T20_{SHOT}.png", GC, (-4.05, -3.0, 1.9), 9.0, int(RES * 0.6), int(RES * 0.6))
elif SHOT.startswith('mech_tilt'):
    shoot(f"{OUT}/T20_{SHOT}.png", (0.0, -1.0, 0.12), (-2.2, -4.6, 5.4), 6.5, int(RES * 0.6), int(RES * 0.6))
elif SHOT.startswith('side'):
    shoot(f"{OUT}/T20_{SHOT}.png", (0.0, -1.0, 0.02), (0.0, 0.0, 3.0), 17.5, rx, int(RES * 0.5))
elif SHOT.startswith('front'):
    shoot(f"{OUT}/T20_{SHOT}.png", (1.0, 0.0, 0.02), (0.0, 0.0, 3.2), 12.5, rx, int(RES * 0.6))
else:
    shoot(f"{OUT}/T20_{SHOT}.png", GC, (0.0, 0.0, 2.6), 20.5, rx, ry)
print("done", round(time.time() - t0, 1))
