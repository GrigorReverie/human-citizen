# Brask art pass renders (painted + thin lines). python art_render.py <mode> [gpu] [low]
# modes: test <livery> <stage> | look | dmg | close | xray | zones | all
import sys, os, math
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
if os.path.isdir(os.path.join(HERE, "pylib")): sys.path.append(os.path.join(HERE, "pylib"))
if "--" in sys.argv: sys.argv = [sys.argv[0]] + sys.argv[sys.argv.index("--") + 1:]
import bpy
from mathutils import Vector
import kit, a2, paint_look, art, art_look

MODE = sys.argv[1] if len(sys.argv) > 1 else "test"
LOW = "low" in sys.argv
OUT = os.path.join(HERE, "out_art"); os.makedirs(OUT, exist_ok=True)
bpy.ops.wm.read_homefile(use_empty=True)
sc = bpy.context.scene
coll = bpy.data.collections.new("noink"); sc.collection.children.link(coll)
sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.cycles.samples = 12 if LOW else 32
if "gpu" in sys.argv:
    try:
        pr = bpy.context.preferences.addons["cycles"].preferences; pr.compute_device_type = 'OPTIX'; pr.get_devices()
        for d in pr.devices: d.use = (d.type == 'OPTIX')
        sc.cycles.device = 'GPU'; sc.cycles.samples = 64
        print("GPU", [d.name for d in pr.devices if d.use], flush=True)
    except Exception as e: print("GPU setup failed", e, flush=True)
sc.cycles.use_denoising = True; sc.cycles.max_bounces = 4; sc.cycles.transmission_bounces = 4
world = bpy.data.worlds.new("w"); sc.world = world; world.use_nodes = True
sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", 'SUN')); sc.collection.objects.link(sun)
cd = bpy.data.cameras.new("cam"); cd.type = 'ORTHO'; cd.clip_end = 600
cam = bpy.data.objects.new("cam", cd); sc.collection.objects.link(cam); sc.camera = cam
GROUND = paint_look.ground(coll)
KEEP = {"sun", "cam"} | {o.name for o in GROUND}
GC = (-math.cos(math.radians(35)) * math.cos(math.radians(45)), -math.cos(math.radians(35)) * math.sin(math.radians(45)), math.sin(math.radians(35)))
HOLD = bpy.data.materials.new("holdout_all"); HOLD.use_nodes = True
_hn = HOLD.node_tree; [_hn.nodes.remove(n) for n in list(_hn.nodes) if n.type == 'BSDF_PRINCIPLED']
_hn.links.new(_hn.nodes.new("ShaderNodeHoldout").outputs[0], _hn.nodes["Material Output"].inputs[0])
paint_look.lights(sc, sun)
sc.view_settings.view_transform = 'Standard'; sc.view_settings.look = 'None'

def clear():
    for o in list(bpy.data.objects):
        if o.name not in KEEP: bpy.data.objects.remove(o, do_unlink=True)
    for coll_ in (bpy.data.meshes, bpy.data.curves, bpy.data.lights):
        for d in list(coll_):
            if d.users == 0: coll_.remove(d)
    for m in list(bpy.data.materials):
        if m.users == 0 and m.name not in ("holdout_all", "sand", "pad", "padrim", "padline", "padline2"): bpy.data.materials.remove(m)
    kit.MATS.clear(); art.CUTMAT = None; art.ATTACH.clear()

def people():
    kit.captain(-31.8, 1.6); kit.captain(-30.8, -2.9); kit.captain(-8.0, -15.6)

SPACE = [False]
def space(on):
    """space backdrop: no ground, near-black sky with a faint blue rim, hard sun."""
    SPACE[0] = on; bg = sc.world.node_tree.nodes["Background"]
    for o in GROUND: o.hide_render = on
    if on:
        bg.inputs[0].default_value = (0.012, 0.016, 0.03, 1); bg.inputs[1].default_value = 1.0; sun.data.energy = 4.0
        sun.rotation_euler = (-Vector((-0.35, -0.75, 0.55)).normalized()).to_track_quat('-Z', 'Y').to_euler()   # light the camera side
    else: paint_look.lights(sc, sun)

def ship(livery, stage, state="land", xray=False, maint=False, glows=None):
    clear(); space(state == "space"); blue = None; vent = ()
    if state == "space":
        a2.build(1.0, 4.5, ramp_pose=1.0, tilt=0.0); glow = 0.0; blue = 9.0
        import damage_model as dm; vent = tuple(dm.state(stage)["breach"])
    elif state == "land": a2.build(0.0, 0.0, ramp_pose=0.0, kneel=1.0); glow = 0.0
    elif state == "fly": a2.build(1.0, 4.5, ramp_pose=1.0, tilt=0.0); glow = 3.0
    else: a2.build(0.0, 4.5, ramp_pose=1.0, tilt=1.0); glow = 7.0
    if glows: glow, blue = glows
    if state != "space": people()
    art.apply(livery, stage, landed=(state == "land"), glow=glow, xray=xray, maint=maint, blue=blue, venting=vent)
    for m in list(bpy.data.materials): paint_look.rebuild(m)
    lines(1600)

def lines(px):
    sc.render.use_freestyle = True; sc.render.line_thickness_mode = 'ABSOLUTE'
    vl = sc.view_layers[0]; fs = vl.freestyle_settings; fs.crease_angle = math.radians(140); fs.as_render_pass = False
    ls = fs.linesets[0] if fs.linesets else fs.linesets.new("ink")
    if ls.linestyle is None: ls.linestyle = bpy.data.linestyles.new("ink")
    ls.linestyle.color = paint_look.WARM_INK; ls.linestyle.alpha = 1.0; ls.linestyle.thickness = 1.0
    ls.select_by_visibility = True; ls.select_by_edge_types = True; ls.select_silhouette = ls.select_border = ls.select_crease = True
    ls.select_by_collection = True; ls.collection = coll; ls.collection_negation = 'EXCLUSIVE'
    sc.render.use_compositing = False
    st = sc.render.image_settings; st.media_type = 'MULTI_LAYER_IMAGE'; st.file_format = 'OPEN_EXR_MULTILAYER'; st.color_depth = '16'

def W(p):   # model point -> world (hull transform)
    return bpy.data.objects["A_hull"].matrix_world @ Vector(p)

def shoot(name, d, tgt, osz, rx, ry):
    if LOW: rx, ry = rx // 2, ry // 2
    path = f"{OUT}/{name}.png"
    d = Vector(d).normalized(); tgt = Vector(tgt)
    cam.location = tgt + d * 200; cd.ortho_scale = osz; cam.rotation_euler = (-d).to_track_quat('-Z', 'Y').to_euler()
    sc.render.resolution_x, sc.render.resolution_y = rx, ry; sc.render.line_thickness = 0.6 + 0.6 * rx / 1000
    bpy.context.view_layer.update(); exr = path[:-4] + ".exr"; lexr = path[:-4] + "_ln.exr"
    sc.render.use_freestyle = False; sc.render.filepath = exr; bpy.ops.render.render(write_still=True)
    vl = sc.view_layers[0]; keep = (sc.cycles.samples, sc.cycles.use_denoising, sc.render.film_transparent)
    sc.cycles.samples, sc.cycles.use_denoising, sc.render.film_transparent = 1, False, True
    vl.material_override = HOLD; sc.render.use_freestyle = True; sc.render.filepath = lexr
    vents = [o for o in bpy.data.objects if o.name.startswith("VENT_")]
    for o in GROUND + vents: o.hide_render = True
    bpy.ops.render.render(write_still=True)
    for o in vents: o.hide_render = False
    for o in GROUND: o.hide_render = SPACE[0]
    vl.material_override = None; sc.cycles.samples, sc.cycles.use_denoising, sc.render.film_transparent = keep
    paint_look.post(exr, path, max(1, round(rx / 600)), lines_exr=lexr)
    os.remove(exr); os.remove(lexr); print("wrote", path, flush=True)

LAND = (GC, (-1.5, 0, 5.0), 78, 1600, 1130)
def whole(name): shoot(name, *LAND)

def zones():
    """paint-zone map: every zone material as a flat colour (what the game recolours)."""
    ship("factory", 0)
    for m in bpy.data.materials:
        zid = None
        if m.name in art_look.ZONES: zid = art_look.ZONE_ID[art_look.ZONES[m.name]]
        elif m.name.startswith("decal_"): zid = art_look.ZONE_ID["decal"]
        elif m.name == "window": zid = art_look.ZONE_ID["glass"]
        elif m.name in ("holdout_all", "sand", "pad", "padrim", "padline", "padline2"): continue
        else: zid = art_look.ZONE_ID["metal"]
        nt = m.node_tree; L = nt.links
        for n in list(nt.nodes):
            if n.type != 'OUTPUT_MATERIAL': nt.nodes.remove(n)
        p = nt.nodes.new("ShaderNodeBsdfDiffuse"); p.inputs[0].default_value = (*zid, 1)
        L.new(p.outputs[0], nt.nodes["Material Output"].inputs[0])
    whole("Z_zones")

FCEN = lambda: ((a2.FPOD[0] + a2.FPOD[1]) / 2, -a2.FPOD[2], a2.FPOD[3])
def closeups(tag, stage):
    fx = FCEN()[0]
    shoot(f"{tag}_wing", (-0.35, -0.5, 0.79), W((8.6, -9.4, 7.4)), 13, 1400, 1000)
    shoot(f"{tag}_engine", (-0.12, -1, 0.32), W((fx - 0.6, -16.4, 7.6)), 12, 1400, 1000)
    shoot(f"{tag}_flank", (-0.3, -1, 0.2), W((-3.6, -8.6, 6.6)), 12, 1400, 1000)
    shoot(f"{tag}_roof", (-0.45, -0.5, 0.75), W((2.6, -1.6, 10.9)), 11, 1400, 1000)
    shoot(f"{tag}_cockpit", (0.55, -0.8, 0.22), W((24.6, -1.8, 6.6)), 8.5, 1400, 1000)
    shoot(f"{tag}_gear", (0.25, -0.96, 0.14), W((10.5, -10.5, 3.2)), 15, 1400, 1000)

def maint_shots(tag):
    shoot(f"{tag}_whole", *LAND)
    shoot(f"{tag}_bay", (-0.25, -1, 0.12), W((-5.5, -9.4, 6.8)), 8, 1400, 1000)
    shoot(f"{tag}_wing", (-0.35, -0.55, 0.76), W((9.0, -8.7, 7.6)), 9, 1400, 1000)
    shoot(f"{tag}_engine", (-0.2, -1, 0.3), W((9.4, -15.0, 5.6)), 11, 1400, 1000)

def eng_shots(tag):
    fx = FCEN()
    shoot(f"{tag}_intake", (0.8, -0.55, 0.2), W((a2.FPOD[1] - 0.5, -a2.FPOD[2], a2.FPOD[3] + 0.3)), 8, 1400, 1000)
    shoot(f"{tag}_nozzles", (-0.82, -0.5, 0.25), W((a2.FPOD[0] - 0.4, -a2.FPOD[2], a2.FPOD[3])), 8, 1400, 1000)

def space_shots(tag):
    tg = Vector((-1.5, 0, 0)) + Vector((0, 0, a2.LIFT + 4.5 + 5.0))
    shoot(f"{tag}", (-0.55, -0.72, 0.42), tg, 70, 1600, 1130)
    shoot(f"{tag}_close", (-0.3, -0.9, 0.35), W((-0.5, -7.0, 8.0)) + Vector((0, 0, 4.5)), 24, 1400, 1000)

if MODE == "space":
    st = int(sys.argv[2]) if len(sys.argv) > 2 and sys.argv[2].isdigit() else 3
    ship("trader", st, "space"); space_shots(f"S{st}")

def noz_shot(name):
    pod = bpy.data.objects["A_fpod-1"]
    shoot(name, (-0.85, -0.45, 0.28), pod.matrix_world @ Vector((a2.FPOD[0] - 0.4, -a2.FPOD[2], a2.FPOD[3])), 8, 1400, 1000)

if MODE == "r13":
    # new engines, clean factory ship landed + nozzles burning in air / in space
    ship("factory", 0); whole("F13_land"); eng_shots("E13")
    ship("factory", 0, "fly", glows=(7.0, 0.4)); noz_shot("E13_noz_air")
    ship("factory", 0, "space", glows=(0.0, 9.0)); noz_shot("E13_noz_space")
    ship("trader", 0); whole("T13_land")
    # maintenance, panels open
    ship("factory", 0, maint=True); maint_shots("M13")
    ship("trader", 0, maint=True); shoot("M13_T_whole", *LAND)
    # damage with the new inside detail
    ship("factory", 2); whole("D13_2_F"); closeups("D13_2_F", 2)
    ship("trader", 3); whole("D13_3_T"); closeups("D13_3_T", 3)
    # x-ray: structure + services
    ship("factory", 0, xray=True); whole("X13_struct")
    shoot("X13_mid", (-0.3, -0.9, 0.45), W((-4.0, -2.0, 6.5)), 22, 1400, 1000)
    shoot("X13_wing", (-0.35, -0.5, 0.79), W((8.6, -9.4, 7.4)), 13, 1400, 1000)
    # venting in space: heavy (engineering only; the side bay is unpressurised) and wrecked
    ship("trader", 2, "space"); space_shots("S13_2")
    ship("trader", 3, "space"); space_shots("S13_3")

if MODE == "maint":
    ship("factory", 0, maint=True); maint_shots("M")
if MODE == "eng":
    ship("factory", 0); eng_shots("E")

if MODE == "test":
    liv = sys.argv[2] if len(sys.argv) > 2 else "factory"; st = int(sys.argv[3]) if len(sys.argv) > 3 else 2
    which = sys.argv[4] if len(sys.argv) > 4 else "whole"
    ship(liv, st)
    if which in ("whole", "both"): whole(f"T_{liv}_{st}")
    if which in ("close", "both"): closeups(f"T_{liv}_{st}", st)

if MODE in ("look", "all"):
    for liv, t in (("factory", "F"), ("trader", "T")):
        ship(liv, 0); whole(f"{t}_land")
        shoot(f"{t}_flank", (-0.3, -0.95, 0.2), W((-5.5, -8.6, 6.6)), 15, 1400, 1000)
        if liv == "factory":
            shoot("F_cockpit", (0.62, -0.72, 0.3), W((24.7, -0.6, 6.6)), 8.5, 1400, 1000)
            shoot("F_engine_front", (0.75, -0.62, 0.22), W((a2.FPOD[1] - 1.0, -a2.FPOD[2], a2.FPOD[3] + 0.3)), 9, 1400, 1000)
            shoot("F_engine_rear", (-0.8, -0.5, 0.3), W((a2.FPOD[0], -a2.FPOD[2], a2.FPOD[3])), 9, 1400, 1000)
    ship("factory", 0, "fly"); whole("F_fly")
    shoot("F_fly_engine", (-0.55, -0.75, 0.35), Vector(FCEN()) + Vector((0, 0, a2.LIFT + 4.5)), 12, 1400, 1000)
    ship("trader", 0, "hover"); shoot("T_hover", GC, (-1.5, 0, 8.5), 78, 1600, 1130)
    shoot("T_hover_engine", (-0.3, -0.95, 0.06), bpy.data.objects["A_fpod-1"].matrix_world @ Vector(FCEN()) + Vector((0, 0, -1.0)), 12, 1400, 1000)
if MODE in ("zones", "all"): zones()
if MODE in ("dmg", "all"):
    for st in (1, 2, 3):
        for liv, t in (("factory", "F"), ("trader", "T")):
            ship(liv, st); whole(f"D{st}_{t}")
            if (st, liv) in ((2, "factory"), (3, "trader")): closeups(f"D{st}_{t}", st)
if MODE in ("xray", "all"):
    ship("factory", 0, xray=True); whole("X_struct")
    shoot("X_wing", (-0.35, -0.5, 0.79), W((8.6, -9.4, 7.4)), 16, 1400, 1000)
    shoot("X_engine", (-0.12, -1, 0.32), W((FCEN()[0] - 0.6, -16.4, 7.6)), 13, 1400, 1000)
print("DONE", MODE, flush=True)
if MODE == "dbg":
    ship("factory", 0)
    for n in [o.name for o in bpy.data.objects if o.name.startswith("A_fstrut-1")]:
        o = bpy.data.objects.get(n)
        if o: print("DBG", n, round(o.matrix_world.determinant(), 3), [round(v, 2) for v in o.matrix_world.translation], flush=True)
    print("DBG st", a2.MOUNTS["A"]["f"][0], a2.MOUNTS["A"]["f"][-1], a2.FPOD, flush=True)
if MODE == "dbg2":
    ship("factory", 0, maint=True)
    from mathutils import Vector as V
    c = W((9.0, -10.5, 7.6))
    for o in bpy.data.objects:
        if o.type != 'MESH': continue
        bb = [o.matrix_world @ V(b) for b in o.bound_box]; mn = V([min(b[i] for b in bb) for i in range(3)]); mx = V([max(b[i] for b in bb) for i in range(3)])
        if all(mn[i] - 0.5 < c[i] < mx[i] + 0.5 for i in range(3)) and (mx - mn).length < 12:
            print("DBG2", o.name, [round(v, 1) for v in mn], [round(v, 1) for v in mx], o.data.materials[0].name if o.data.materials else "", flush=True)
