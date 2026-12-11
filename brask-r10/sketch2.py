# A round 2 renders. python sketch2.py stills|anim [fast]
import sys, os, json, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
if "--" in sys.argv: sys.argv = [sys.argv[0]] + sys.argv[sys.argv.index("--") + 1:]
import bpy
from mathutils import Vector
from bpy_extras.object_utils import world_to_camera_view
import kit, a2

MODE = sys.argv[1] if len(sys.argv) > 1 else "stills"
FAST = "fast" in sys.argv
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "out2"); os.makedirs(OUT, exist_ok=True)
bpy.ops.wm.read_homefile(use_empty=True)
sc = bpy.context.scene
bpy.ops.mesh.primitive_plane_add(size=400, location=(0, 0, 0))
g = bpy.context.object; g.is_shadow_catcher = True; g.name = "ground"; g.data.materials.append(kit.mat("gnd", (1, 1, 1)))
coll = bpy.data.collections.new("noink"); sc.collection.children.link(coll); sc.collection.objects.unlink(g); coll.objects.link(g)
sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.cycles.samples = 6 if FAST else (8 if MODE == "anim" else 20); sc.cycles.use_denoising = not FAST
if "gpu" in sys.argv:   # PC: RTX via OptiX
    try:
        pr = bpy.context.preferences.addons["cycles"].preferences; pr.compute_device_type = 'OPTIX'; pr.get_devices()
        for d in pr.devices: d.use = (d.type == 'OPTIX')
        sc.cycles.device = 'GPU'
    except Exception as e: print("GPU setup failed", e, flush=True)
sc.cycles.max_bounces = 2; sc.render.film_transparent = True; sc.view_settings.view_transform = 'Standard'
sc.render.use_freestyle = True; sc.render.line_thickness_mode = 'ABSOLUTE'
fs = sc.view_layers[0].freestyle_settings; fs.crease_angle = math.radians(150)
ls = fs.linesets[0] if fs.linesets else fs.linesets.new("ink")
if ls.linestyle is None: ls.linestyle = bpy.data.linestyles.new("ink")
ls.linestyle.color = (0.1, 0.1, 0.11); ls.linestyle.thickness = 1.5
ls.select_by_visibility = True; ls.select_by_edge_types = True; ls.select_silhouette = ls.select_border = ls.select_crease = True
ls.select_by_collection = True; ls.collection = coll; ls.collection_negation = 'EXCLUSIVE'
world = bpy.data.worlds.new("w"); sc.world = world; world.use_nodes = True
bg = world.node_tree.nodes["Background"]; bg.inputs[0].default_value = (0.93, 0.92, 0.9, 1); bg.inputs[1].default_value = 0.9
sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", 'SUN')); sc.collection.objects.link(sun)
sun.data.energy = 3.2; sun.data.angle = math.radians(4)
sun.rotation_euler = (-Vector((0.35, 0.55, 0.76)).normalized()).to_track_quat('-Z', 'Y').to_euler()
cd = bpy.data.cameras.new("cam"); cd.type = 'ORTHO'; cd.clip_end = 400
cam = bpy.data.objects.new("cam", cd); sc.collection.objects.link(cam); sc.camera = cam
KEEP = {"ground", "sun", "cam"}
kit.MATS.clear(); P = kit.palette()
g34 = (math.cos(math.radians(35)) * math.cos(math.radians(-45)), math.cos(math.radians(35)) * math.sin(math.radians(-45)), math.sin(math.radians(35)))

def clear():
    for o in list(bpy.data.objects):
        if o.name not in KEEP: bpy.data.objects.remove(o, do_unlink=True)
    for m in list(bpy.data.meshes):
        if m.users == 0: bpy.data.meshes.remove(m)

def scene(pose, z0, ramp_pose=None, people=True, kneel=0.0):
    clear()
    r = a2.build(pose, z0, ramp_pose=ramp_pose, kneel=kneel)
    if people:
        kit.captain(-36.0, -3.4); kit.captain(13.6, -10.6)
    return r

def shoot(path, d, up_top, tgt, osz, rx, ry, labels=None, decks=None):
    d = Vector(d).normalized(); tgt = Vector(tgt)
    cam.location = tgt + d * 150; cd.ortho_scale = osz
    cam.rotation_euler = (0, 0, 0) if up_top else (-d).to_track_quat('-Z', 'Y').to_euler()
    sc.render.resolution_x, sc.render.resolution_y = rx, ry
    sc.render.line_thickness = 1.5 * rx / 1600 + 0.4
    bpy.context.view_layer.update(); sc.render.filepath = path
    bpy.ops.render.render(write_still=True)
    if labels is None: return None
    px = lambda p: (lambda v: [round(v.x * rx, 1), round((1 - v.y) * ry, 1)])(world_to_camera_view(sc, cam, Vector(p)))
    return {"w": rx, "h": ry, "labels": [[k, t, px(p)] for k, t, p in labels],
            "decks": [[n, px((x0, 0, z)), px((x1, 0, z))] for n, z, x0, x1 in (decks or [])], "scale10": [px((0, 0, 0)), px((10, 0, 0))]}

if MODE == "stills":
    info = {"views": {}}
    labels, decks = scene(0.0, 0.0)
    info["views"]["side"] = shoot(f"{OUT}/A2_side.png", (0, -1, 0), False, (-1.5, 0, 7.2), 70, 1600, 600, labels, decks)
    info["views"]["top"] = shoot(f"{OUT}/A2_top.png", (0, 0, 1), True, (-1.5, 0, 0), 70, 1600, 900, labels, [])
    info["views"]["q34"] = shoot(f"{OUT}/A2_q34.png", g34, False, (-1.5, 0, 5.5), 72, 1600, 1100, labels, [])
    shoot(f"{OUT}/A2_leg.png", g34, False, (10.6, -7.4, 3.0), 13, 1200, 1000)
    shoot(f"{OUT}/A2_cockpit.png", (0.75, -0.66, 0.1), False, (24.5, 0, 7.6), 12, 1200, 800)
    shoot(f"{OUT}/A2_cockpit_side.png", (0, -1, 0), False, (22.5, 0, 6.8), 14, 1200, 700)
    shoot(f"{OUT}/A2_rleg.png", (-0.55, -0.62, 0.56), False, (-21.0, -11.5, 4.2), 17, 1200, 1000)
    scene(1.0, 4.5)
    shoot(f"{OUT}/A2_stowed_q34.png", g34, False, (-1.5, 0, 9.0), 72, 1600, 1100)
    shoot(f"{OUT}/A2_stowed_side.png", (0, -1, 0), False, (-1.5, 0, 9.5), 70, 1600, 650)
    shoot(f"{OUT}/A2_stowed_leg.png", g34, False, (10.6, -7.4, 7.0), 13, 1200, 1000)
    # leg fold sequence close-up
    for i, p in enumerate([1.0, 0.82, 0.45, 0.2, 0.0]):
        scene(p, 3.0, ramp_pose=1.0, people=False)
        shoot(f"{OUT}/A2_fold{i}.png", (0, -1, 0), False, (10.2, -7, 6.2), 11, 900, 900)
    json.dump(info, open(f"{OUT}/A2.json", "w"), indent=1)
if MODE in ("stills", "kneel"):
    # kneel: standing vs kneeling with the ramp open, same framing
    kinfo = {}
    for tag, k in (("stand", 0.0), ("kneel", 1.0)):
        scene(0.0, 0.0, ramp_pose=0.0, kneel=k)
        bpy.context.view_layer.update()
        ra = bpy.data.objects["RAMP_a"]; zs = [(ra.matrix_world @ v.co).z for v in ra.data.vertices]
        hinge = max(zs); kinfo[tag] = {"hinge": round(hinge - 0.2, 2)}
        shoot(f"{OUT}/A2_{tag}_side.png", (0, -1, 0), False, (-16, 0, 6.0), 44, 1400, 640)
        shoot(f"{OUT}/A2_{tag}_q34.png", g34, False, (-1.5, 0, 5.5), 72, 1600, 1100)
        shoot(f"{OUT}/A2_{tag}_rleg.png", (-0.55, -0.62, 0.56), False, (-21.0, -11.5, 3.6), 17, 1200, 1000)
        shoot(f"{OUT}/A2_{tag}_stern.png", (-0.8, -0.45, 0.4), False, (-27, 0, 3.5), 26, 1300, 1000)
    json.dump(kinfo, open(f"{OUT}/kneel.json", "w"), indent=1)
if MODE == "look":
    for tag, g, z, k, rp in (("land", 0.0, 0.0, 0.0, 1.0), ("fly", 1.0, 4.5, 0.0, 1.0), ("kneel", 0.0, 0.0, 1.0, 0.0)):
        scene(g, z, ramp_pose=rp, kneel=k)
        shoot(f"/tmp/l_{tag}_q34.png", g34, False, (-1.5, 0, 5.5 + z), 72, 1000, 690)
        shoot(f"/tmp/l_{tag}_low.png", (-0.5, -0.75, 0.2), False, (-8, -6, 4 + z), 46, 1000, 690)
        shoot(f"/tmp/l_{tag}_nose.png", g34, False, (22, 0, 6.5 + z), 20, 1000, 690)
        shoot(f"/tmp/l_{tag}_side.png", (0, -1, 0), False, (0, 0, 6 + z), 64, 1000, 400)
if MODE == "test":
    for tag, g, z in (("dn", 0.0, 0.0), ("mid", 0.5, 3.0), ("open", 0.82, 3.0), ("up", 1.0, 3.0)):
        scene(g, z, ramp_pose=1.0)
        shoot(f"/tmp/t_{tag}_leg.png", g34, False, (10.6, -7.4, 3.0 + z), 14, 700, 600)
        shoot(f"/tmp/t_{tag}_rleg.png", (-0.55, -0.62, 0.56), False, (-20.0, -11.5, 4.2 + z), 18, 700, 600)
        shoot(f"/tmp/t_{tag}_side.png", (0, -1, 0), False, (-6, 0, 5 + z), 50, 900, 450)
if MODE == "anim":
    # real-time landing, 12 fps. (gear, hover, ramp, kneel) per frame; times in seconds.
    FPS = 12
    ease = lambda t: t * t * (3 - 2 * t)
    def ph(t, t0, t1): return ease(min(1.0, max(0.0, (t - t0) / (t1 - t0))))
    def state(t):
        g = 1.0 - 0.18 * ph(t, 1.5, 2.6) - 0.82 * ph(t, 2.6, 8.0)
        z = 4.5 - 4.7 * ph(t, 7.0, 12.0)
        if t > 12.0:   # touchdown: oleos take the load and settle back (small damped rebound)
            u = t - 12.0; z = -0.2 * math.exp(-2.2 * u) * math.cos(4.5 * u)
        k = ph(t, 14.0, 18.0)
        r = 1.0 - ph(t, 18.6, 24.6)
        return g, z, r, k
    T = 27.0; N = int(T * FPS)
    which = sys.argv[2] if len(sys.argv) > 2 and sys.argv[2] in ("ship", "leg", "rleg") else "ship"
    lo = int(sys.argv[3]) if len(sys.argv) > 3 and sys.argv[3].isdigit() else 0
    hi = int(sys.argv[4]) if len(sys.argv) > 4 and sys.argv[4].isdigit() else N
    os.makedirs(f"{OUT}/rt_{which}", exist_ok=True)
    clear(); PB = kit.palette()
    BODY, BASE = a2.body_static(PB)
    kit.captain(-36.0, -3.4); kit.captain(13.6, -10.6)
    prev_key, prev_png = None, None
    def is_dyn(o): return o.name.startswith(("LEG_", "RAMP")) or "_door" in o.name
    for i in range(lo, min(hi, N)):
        p, z, rp, kn = state(i / FPS)
        key = tuple(round(v, 4) for v in (p, z, rp, kn))
        dst = f"{OUT}/rt_{which}/{i:04d}.png"
        if i > lo and key == prev_key:   # nothing moves: reuse the last frame
            import shutil; shutil.copy(prev_png, dst); print("frame", i, "(held)", flush=True); continue
        prev_key, prev_png = key, dst
        for o in [o for o in bpy.data.objects if is_dyn(o)]: bpy.data.objects.remove(o, do_unlink=True)
        for m in list(bpy.data.meshes):
            if m.users == 0: bpy.data.meshes.remove(m)
        a2.pose_dynamic(PB, BODY, BASE, p, z, ramp_pose=rp, kneel=kn)
        if which == "ship":
            shoot(f"{OUT}/rt_ship/{i:04d}.png", g34, False, (-1.5, 0, 7.0), 76, 800, 566)
        else:
            shoot(f"{OUT}/rt_leg/{i:04d}.png", g34, False, (10.6, -7.4, 4.6), 15, 600, 600)
        print("frame", i, flush=True)
