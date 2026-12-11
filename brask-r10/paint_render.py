# Round 9 Brask in the locked "Painted + thin lines" look.
# python paint_render.py test | stills | anim ship|leg [lo hi] | heads
import sys, os, math, shutil
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
if os.path.isdir(os.path.join(HERE, "pylib")): sys.path.append(os.path.join(HERE, "pylib"))   # PC: Pillow + OpenEXR
if "--" in sys.argv: sys.argv = [sys.argv[0]] + sys.argv[sys.argv.index("--") + 1:]
import bpy
from mathutils import Vector
import kit, a2, paint_look

MODE = sys.argv[1] if len(sys.argv) > 1 else "test"
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "out4"); os.makedirs(OUT, exist_ok=True)
bpy.ops.wm.read_homefile(use_empty=True)
sc = bpy.context.scene
coll = bpy.data.collections.new("noink"); sc.collection.children.link(coll)
sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.cycles.samples = 10 if MODE == "anim" else 24
if "gpu" in sys.argv:   # PC: RTX via OptiX
    try:
        pr = bpy.context.preferences.addons["cycles"].preferences; pr.compute_device_type = 'OPTIX'; pr.get_devices()
        for d in pr.devices: d.use = (d.type == 'OPTIX')
        sc.cycles.device = 'GPU'; sc.cycles.samples = 24 if MODE == "anim" else 48
        print("GPU", [d.name for d in pr.devices if d.use], flush=True)
    except Exception as e: print("GPU setup failed", e, flush=True)
sc.cycles.use_denoising = True; sc.cycles.max_bounces = 3
world = bpy.data.worlds.new("w"); sc.world = world; world.use_nodes = True
sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", 'SUN')); sc.collection.objects.link(sun)
cd = bpy.data.cameras.new("cam"); cd.type = 'ORTHO'; cd.clip_end = 600
cam = bpy.data.objects.new("cam", cd); sc.collection.objects.link(cam); sc.camera = cam
GROUND = [] if MODE == "heads" else paint_look.ground(coll)
sc.render.film_transparent = MODE == "heads"
KEEP = {"sun", "cam"} | {o.name for o in GROUND}
kit.MATS.clear(); P = kit.palette()
# fixed landing heading: camera from the stern corner (-x,-y), 35 deg down -> ramp lower-left, nose upper-right
GC = (-math.cos(math.radians(35)) * math.cos(math.radians(45)), -math.cos(math.radians(35)) * math.sin(math.radians(45)), math.sin(math.radians(35)))

def clear():
    for o in list(bpy.data.objects):
        if o.name not in KEEP: bpy.data.objects.remove(o, do_unlink=True)
    for m in list(bpy.data.meshes):
        if m.users == 0: bpy.data.meshes.remove(m)

def people():
    kit.captain(-31.8, 1.6); kit.captain(-30.8, -2.9); kit.captain(-8.0, -15.6)

def shoot(path, d, tgt, osz, rx, ry, spin=0.0):
    d = Vector(d).normalized(); tgt = Vector(tgt)
    if spin:   # orbit camera + sun together = ship turned by -spin, same light in screen space
        from mathutils import Matrix
        R = Matrix.Rotation(spin, 3, 'Z'); d = R @ d
    cam.location = tgt + d * 200; cd.ortho_scale = osz
    cam.rotation_euler = (-d).to_track_quat('-Z', 'Y').to_euler()
    sc.render.resolution_x, sc.render.resolution_y = rx, ry
    sc.render.line_thickness = 0.6 + 0.6 * rx / 1000
    bpy.context.view_layer.update(); exr = path[:-4] + ".exr"; lexr = path[:-4] + "_ln.exr"
    # pass 1: shaded picture, no lines
    sc.render.use_freestyle = False; sc.render.filepath = exr; bpy.ops.render.render(write_still=True)
    # pass 2: lines only (everything held out, 1 sample) so the paint filter never smears them
    vl = sc.view_layers[0]; keep = (sc.cycles.samples, sc.cycles.use_denoising, sc.render.film_transparent)
    sc.cycles.samples, sc.cycles.use_denoising, sc.render.film_transparent = 1, False, True
    vl.material_override = HOLD; sc.render.use_freestyle = True; sc.render.filepath = lexr
    for o in GROUND: o.hide_render = True
    bpy.ops.render.render(write_still=True)
    for o in GROUND: o.hide_render = False
    vl.material_override = None; sc.cycles.samples, sc.cycles.use_denoising, sc.render.film_transparent = keep
    paint_look.post(exr, path, max(1, round(rx / 600)), keep_alpha=sc.render.film_transparent, lines_exr=lexr)
    if "keepexr" not in sys.argv: os.remove(exr); os.remove(lexr)

LOOK_SET = [False]
HOLD = bpy.data.materials.new("holdout_all"); HOLD.use_nodes = True
_hn = HOLD.node_tree; [_hn.nodes.remove(n) for n in list(_hn.nodes) if n.type == 'BSDF_PRINCIPLED']
_hn.links.new(_hn.nodes.new("ShaderNodeHoldout").outputs[0], _hn.nodes["Material Output"].inputs[0])
def look(px_w, kuwa=None):
    if LOOK_SET[0]:
        for m in list(bpy.data.materials): paint_look.rebuild(m)
        return
    paint_look.apply(sc, sun, coll, px_w, kuwa); LOOK_SET[0] = True

if MODE in ("test", "stills"):
    clear(); a2.build(0.0, 0.0, ramp_pose=0.0, kneel=1.0); people(); look(1600)
    shoot(f"{OUT}/P_land_q34.png", GC, (-1.5, 0, 5.0), 78, 1600, 1130)
    if MODE == "stills":
        shoot(f"{OUT}/P_ramp.png", GC, (-27, -1, 3.0), 30, 1400, 1000)
        shoot(f"{OUT}/P_stern_side.png", (-0.35, -0.94, 0.12), (-24, 0, 4.5), 30, 1400, 900)
        clear(); a2.build(0.0, 0.0, ramp_pose=1.0, kneel=0.0); people(); look(1600)
        shoot(f"{OUT}/P_stern_shut.png", (-0.35, -0.94, 0.12), (-24, 0, 5.5), 30, 1400, 900)
        clear(); a2.build(0.0, 4.5, ramp_pose=1.0, tilt=1.0); people(); look(1600)
        shoot(f"{OUT}/P_hover_q34.png", GC, (-1.5, 0, 8.5), 78, 1600, 1130)
        shoot(f"{OUT}/P_hover_front.png", (1, -0.02, 0.16), (0, 0, 11.5), 50, 1400, 900)
        clear(); a2.build(1.0, 4.5, ramp_pose=1.0, tilt=0.0); people(); look(1600)
        shoot(f"{OUT}/P_fly_q34.png", GC, (-1.5, 0, 9.0), 78, 1600, 1130)
        shoot(f"{OUT}/P_fly_front.png", (1, -0.02, 0.16), (0, 0, 9.5), 46, 1400, 800)
        shoot(f"{OUT}/P_fly_side.png", (0, -1, 0.05), (0, 0, 9.5), 66, 1600, 640)

if MODE == "fronts":
    clear(); a2.build(0.0, 4.5, ramp_pose=1.0, tilt=1.0); people(); look(1400)
    shoot(f"{OUT}/P_hover_front.png", (1, -0.02, 0.16), (0, 0, 11.5), 50, 1400, 900)
    clear(); a2.build(1.0, 4.5, ramp_pose=1.0, tilt=0.0); people(); look(1400)
    shoot(f"{OUT}/P_fly_front.png", (1, -0.02, 0.16), (0, 0, 9.5), 46, 1400, 800)

if MODE == "anim":
    FPS = 12
    ease = lambda t: t * t * (3 - 2 * t)
    def ph(t, t0, t1): return ease(min(1.0, max(0.0, (t - t0) / (t1 - t0))))
    def state(t):
        """flight -> hover tilt while descending, gear out, touchdown, pods swing level, kneel, door up + ramp down."""
        tl = ph(t, 0.5, 4.0)                                   # pods: flight (0) -> hover (1)
        tl = tl - ph(t, 15.0, 18.0)                             # after touchdown they swing level again
        g = 1.0 - 0.18 * ph(t, 4.0, 5.0) - 0.82 * ph(t, 5.0, 10.0)
        z = 10.0 - 5.5 * ph(t, 0.0, 10.0) - 4.7 * ph(t, 10.0, 14.0)
        if t > 14.0:
            u = t - 14.0; z = -0.2 * math.exp(-2.2 * u) * math.cos(4.5 * u)
        k = ph(t, 18.5, 22.0)
        r = 1.0 - ph(t, 22.5, 29.5)
        return g, z, r, k, tl
    T = 31.0; N = int(T * FPS)
    which = sys.argv[2] if len(sys.argv) > 2 else "ship"
    nums = [int(a) for a in sys.argv[3:] if a.isdigit()]
    lo = nums[0] if nums else 0
    hi = nums[1] if len(nums) > 1 else N
    os.makedirs(f"{OUT}/rt_{which}", exist_ok=True)
    clear(); PB = kit.palette()
    BODY, BASE = a2.body_static(PB); people()
    prev_key, prev_png = None, None
    def is_dyn(o): return o.name.startswith(("LEG_", "RAMP")) or "_door" in o.name
    rx, ry = (1000, 708) if which == "ship" else ((900, 640) if which == "stern" else (640, 640))
    for i in range(lo, min(hi, N)):
        p, z, rp, kn, tl = state(i / FPS)
        key = tuple(round(v, 4) for v in (p, z, rp, kn, tl))
        dst = f"{OUT}/rt_{which}/{i:04d}.png"
        if os.path.exists(dst) and "redo" not in sys.argv:
            prev_key, prev_png = key, dst; print("frame", i, "(exists)", flush=True); continue
        if i > lo and key == prev_key:
            shutil.copy(prev_png, dst); print("frame", i, "(held)", flush=True); continue
        prev_key, prev_png = key, dst
        for o in [o for o in bpy.data.objects if is_dyn(o)]: bpy.data.objects.remove(o, do_unlink=True)
        for m in list(bpy.data.meshes):
            if m.users == 0: bpy.data.meshes.remove(m)
        a2.pose_dynamic(PB, BODY, BASE, p, z, ramp_pose=rp, kneel=kn, tilt=tl)
        look(rx)
        if which == "ship": shoot(dst, GC, (-1.5, 0, 7.5), 84, rx, ry)
        elif which == "stern": shoot(dst, (-0.55, -0.72, 0.42), (-24.5, 0, 5.0), 34, rx, ry)
        else: shoot(dst, GC, (10.5, -11.0, 6.0), 22, rx, ry)
        print("frame", i, flush=True)

if MODE == "heads":
    # 16 flight headings: gear up, ramp shut, engines lit; transparent sprites, same sun in screen space
    clear(); a2.build(1.0, 0.0, ramp_pose=1.0); look(900)
    glow = bpy.data.materials.new("nozglow"); glow.use_nodes = True
    gp = glow.node_tree.nodes.get("Principled BSDF"); gp.inputs["Base Color"].default_value = (0.2, 0.1, 0.05, 1)
    gp.inputs["Emission Color"].default_value = (1.0, 0.55, 0.22, 1); gp.inputs["Emission Strength"].default_value = 5.0
    for o in bpy.data.objects:
        if "_nozin" in o.name: o.data.materials.clear(); o.data.materials.append(glow)
    os.makedirs(f"{OUT}/heads", exist_ok=True)
    s0 = sun.rotation_euler.copy()
    for h in range(16):
        a = math.radians(22.5 * h)   # heading h: ship nose turned a deg counter-clockwise from the landing heading
        sun.rotation_euler = s0; sun.rotation_euler.z = s0.z - a
        shoot(f"{OUT}/heads/h{h:02d}.png", GC, (-1.0, 0, 6.5), 74, 900, 900, spin=-a)
        print("heading", h, flush=True)

# ---- round 11 studies: nose endings + engine mounts
FQ = (0.579, -0.579, 0.574)          # front-left corner, 35 deg down (the game's view from the nose corner)
NOSES = ["r10", "chisel", "visor", "prow", "point"]
MNTS = ["A", "B", "C", "D"]
LOW = "low" in sys.argv
def _res(w, h): return (w // 2, h // 2) if LOW else (w, h)
if MODE == "nose":
    vs = [a for a in sys.argv[2:] if a in NOSES] or NOSES
    for v in vs:
        a2.NOSE = v; a2.set_mount("A")
        clear(); a2.build(0.0, 0.0, ramp_pose=1.0); people(); look(1400)
        shoot(f"{OUT}/N_{v}_q34.png", FQ, (23.0, 0, 7.6), 17, *_res(1400, 1000))
        shoot(f"{OUT}/N_{v}_side.png", (0.03, -1, 0.08), (22.5, 0, 7.6), 15, *_res(1400, 800))
        shoot(f"{OUT}/N_{v}_front.png", (1, -0.35, 0.22), (24.0, 0, 7.8), 13, *_res(1400, 1000))
MC = (-0.35, -0.5, 0.79)                # close on the front-left mount, from behind the wing (shows its planform)
if MODE == "mount":
    vs = [a for a in sys.argv[2:] if a in MNTS] or MNTS
    for v in vs:
        a2.NOSE = "point"; a2.set_mount(v)
        for tag, pose, tl in (("fly", 1.0, 0.0), ("hover", 0.0, 1.0)):
            clear(); a2.build(pose, 4.5, ramp_pose=1.0, tilt=tl); people(); look(1400)
            shoot(f"{OUT}/M_{v}_{tag}_front.png", (1, -0.02, 0.16), (0, 0, 11.0), 48, *_res(1400, 900))
            shoot(f"{OUT}/M_{v}_{tag}_q34.png", GC, (-1.5, 0, 9.5), 84, *_res(1400, 1000))
            shoot(f"{OUT}/M_{v}_{tag}_close.png", MC, (8.5, -10.5, 10.0), 22, *_res(1400, 1000))
    a2.set_mount("A")
if MODE == "mloop":
    v = sys.argv[2]; a2.NOSE = "point"; a2.set_mount(v)
    os.makedirs(f"{OUT}/ml_{v}", exist_ok=True); N = 19
    for i in range(N):
        t = a2._ease(i / (N - 1))
        clear(); a2.build(1.0, 4.5, ramp_pose=1.0, tilt=t); look(800)
        shoot(f"{OUT}/ml_{v}/{i:04d}.png", MC, (7.5, -10.5, 10.5), 26, 800, 600)
    a2.set_mount("A")
