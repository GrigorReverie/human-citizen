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
    for x, y in ((-31.8, 1.6), (-30.8, -2.9), (-8.0, -15.6)):
        for o in kit.captain(x, y): o["person"] = 1

SPACE = [False]
def space(on):
    """space backdrop: no ground, near-black sky with a faint blue rim, hard sun."""
    SPACE[0] = on; bg = sc.world.node_tree.nodes["Background"]
    for o in GROUND: o.hide_render = on
    if on:
        bg.inputs[0].default_value = (0.012, 0.016, 0.03, 1); bg.inputs[1].default_value = 1.0; sun.data.energy = 4.0
        sun.rotation_euler = (-Vector((-0.35, -0.75, 0.55)).normalized()).to_track_quat('-Z', 'Y').to_euler()   # light the camera side
    else: paint_look.lights(sc, sun)

def ship(livery, stage, state="land", xray=False, maint=False, glows=None, zones=None):
    import damage_model as dm
    clear(); space(state == "space"); blue = None; vent = ()
    if state == "space":
        a2.build(1.0, 4.5, ramp_pose=1.0, tilt=0.0); glow = 0.0; blue = 9.0
        vent = tuple(dm.state(dm.PRESETS[stage] if zones is None else zones)["breach"])
    elif state == "land": a2.build(0.0, 0.0, ramp_pose=0.0, kneel=1.0); glow = 0.0
    elif state == "fly": a2.build(1.0, 4.5, ramp_pose=1.0, tilt=0.0); glow = 3.0
    else: a2.build(0.0, 4.5, ramp_pose=1.0, tilt=1.0); glow = 7.0
    if glows: glow, blue = glows
    if state != "space": people()
    art.apply(livery, stage, landed=(state == "land"), glow=glow, xray=xray, maint=maint, blue=blue, venting=vent, zones=zones)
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

def shoot(name, d, tgt, osz, rx, ry, spin=0.0, alpha=False, path=None, heights=None):
    """painted still: pass 1 shaded, pass 2 thin lines, numpy paint pass. spin orbits camera + sun together (= ship turned by -spin).
    alpha = transparent background, no ground (sprites). heights = (z0, z1): also bake front + back height maps (heightmap RULE)."""
    if LOW: rx, ry = rx // 2, ry // 2
    path = path or f"{OUT}/{name}.png"
    d = Vector(d).normalized(); tgt = Vector(tgt)
    if spin:
        from mathutils import Matrix
        d = Matrix.Rotation(spin, 3, 'Z') @ d
    cam.location = tgt + d * 200; cd.ortho_scale = osz; cam.rotation_euler = (-d).to_track_quat('-Z', 'Y').to_euler()
    sc.render.resolution_x, sc.render.resolution_y = rx, ry; sc.render.line_thickness = 0.6 + 0.6 * rx / 1000
    bpy.context.view_layer.update(); exr = path[:-4] + ".exr"; lexr = path[:-4] + "_ln.exr"
    if alpha:
        for o in GROUND: o.hide_render = True
    sc.render.film_transparent = alpha
    sc.render.use_freestyle = False; sc.render.filepath = exr; bpy.ops.render.render(write_still=True)
    vl = sc.view_layers[0]; keep = (sc.cycles.samples, sc.cycles.use_denoising, sc.render.film_transparent)
    sc.cycles.samples, sc.cycles.use_denoising, sc.render.film_transparent = 1, False, True
    vl.material_override = HOLD; sc.render.use_freestyle = True; sc.render.filepath = lexr
    vents = [o for o in bpy.data.objects if o.name.startswith("VENT_")]
    for o in GROUND + vents: o.hide_render = True
    bpy.ops.render.render(write_still=True)
    for o in vents: o.hide_render = False
    vl.material_override = None; sc.cycles.samples, sc.cycles.use_denoising, sc.render.film_transparent = keep
    paint_look.post(exr, path, max(1, round(rx / 600)), keep_alpha=alpha, lines_exr=lexr)
    os.remove(exr); os.remove(lexr); print("wrote", path, flush=True)
    if heights: height_maps(path, *heights)
    for o in GROUND: o.hide_render = SPACE[0] or alpha
    sc.render.film_transparent = False

# ---------------------------------------------------------------- height maps (RULE 2026-12-10: every pre-rendered asset)
def _hmat(name, back):
    m = bpy.data.materials.get(name)
    if m: return m
    m = bpy.data.materials.new(name); m.use_nodes = True; nt = m.node_tree; L = nt.links
    for n in list(nt.nodes):
        if n.type != 'OUTPUT_MATERIAL': nt.nodes.remove(n)
    geo = nt.nodes.new("ShaderNodeNewGeometry"); sx = nt.nodes.new("ShaderNodeSeparateXYZ"); L.new(geo.outputs["Position"], sx.inputs[0])
    em = nt.nodes.new("ShaderNodeEmission"); L.new(sx.outputs[2], em.inputs["Strength"]); em.inputs[0].default_value = (1, 1, 1, 1)
    sh = em.outputs[0]
    if back:   # front faces let the ray through, the first back face behind them is written: the far side of the volume
        tr = nt.nodes.new("ShaderNodeBsdfTransparent"); mx = nt.nodes.new("ShaderNodeMixShader")
        L.new(geo.outputs["Backfacing"], mx.inputs[0]); L.new(tr.outputs[0], mx.inputs[1]); L.new(em.outputs[0], mx.inputs[2]); sh = mx.outputs[0]
    L.new(sh, nt.nodes["Material Output"].inputs[0])
    return m

def height_maps(path, z0, z1, skip=("VENT_",)):
    """front + back height maps of what the camera sees, same framing as the still: 16-bit grey PNGs (black z0, white z1, in metres
    world height) + _h.json. Small moving things (captains) are left out: the game shadows them as capsules."""
    import json, numpy as np, OpenEXR
    from PIL import Image
    vl = sc.view_layers[0]
    keep = (sc.cycles.samples, sc.cycles.use_denoising, sc.render.film_transparent, sc.cycles.filter_width, sc.render.use_freestyle,
            sc.cycles.transparent_max_bounces, sc.render.image_settings.media_type, sc.render.image_settings.file_format, sc.render.image_settings.color_depth)
    hide = [o for o in bpy.data.objects if o.name.startswith(skip) or o.name.startswith("CAPT") or o in GROUND or o.get("person")]
    was = [o.hide_render for o in hide]
    for o in hide: o.hide_render = True
    sc.cycles.samples, sc.cycles.use_denoising, sc.render.film_transparent, sc.cycles.filter_width = 1, False, True, 0.01
    sc.render.use_freestyle = False; sc.cycles.transparent_max_bounces = 64
    st = sc.render.image_settings; st.media_type = 'IMAGE'; st.file_format = 'OPEN_EXR'; st.color_depth = '32'
    out = {}
    inner = [o for o in bpy.data.objects if not o.hide_render and (o.name.startswith(("ART_", "VENT_")) or "_core" in o.name)]
    for tag, back in (("h", False), ("hb", True)):
        for o in inner: o.hide_render = back      # the back layer is the far side of the skins, not the structure inside
        vl.material_override = _hmat("HGT_back" if back else "HGT_front", back)
        ex = path[:-4] + f"_{tag}.exr"; sc.render.filepath = ex; bpy.ops.render.render(write_still=True)
        ch = OpenEXR.File(ex).channels()
        px = next(v.pixels for k, v in ch.items() if k in ("RGBA", "RGB", "R") or k.endswith("R")).astype(np.float32)
        if px.ndim == 3 and px.shape[2] >= 4: z, a = px[..., 0], px[..., 3]
        elif px.ndim == 3: z, a = px[..., 0], np.ones(px.shape[:2], np.float32)
        else:
            z = px; a = next(v.pixels for k, v in ch.items() if k.endswith("A")).astype(np.float32) if any(k.endswith("A") for k in ch) else np.ones_like(px)
        zz = np.where(a > 0.5, z / np.maximum(a, 1e-4), z0)
        v = np.clip((zz - z0) / (z1 - z0), 0, 1) * 65535
        v[a <= 0.5] = 0
        Image.fromarray(v.astype(np.uint16)).save(path[:-4] + f"_{tag}.png")
        os.remove(ex); out[tag] = os.path.basename(path[:-4] + f"_{tag}.png")
    for o in inner: o.hide_render = False
    vl.material_override = None
    (sc.cycles.samples, sc.cycles.use_denoising, sc.render.film_transparent, sc.cycles.filter_width, sc.render.use_freestyle,
     sc.cycles.transparent_max_bounces, st.media_type, st.file_format, st.color_depth) = keep
    for o, w in zip(hide, was): o.hide_render = w
    d = -(cam.rotation_euler.to_matrix() @ Vector((0, 0, 1)))
    info = dict(front=out["h"], back=out["hb"], z0=z0, z1=z1, encoding="16-bit grey: z = z0 + v / 65535 * (z1 - z0) metres; 0 = empty",
                ortho_m=cd.ortho_scale, px=[sc.render.resolution_x, sc.render.resolution_y], m_per_px=cd.ortho_scale / max(sc.render.resolution_x, sc.render.resolution_y),
                cam_dir=[round(c, 4) for c in d], cam_target=[round(c, 3) for c in (cam.location + d * 200)])
    json.dump(info, open(path[:-4] + "_h.json", "w"), indent=1)
    print("heights", path, flush=True)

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

# ---------------------------------------------------------------- round 14: per-zone damage sheets, videos, headings
import damage_model as dm
ZSHOT = {   # zone -> close-up (direction, model-coord target, ortho size); right side + centre zones, the left mirrors
    "pod_2": ((-0.12, -1, 0.32), lambda: (FCEN()[0] - 0.6, -16.4, 7.6), 12),
    "pod_4": ((-0.35, -1, 0.3), lambda: ((a2.RPOD[0] + a2.RPOD[1]) / 2, -16.8, 9.4), 12),
    "wing_FR": ((-0.35, -0.5, 0.79), lambda: (8.6, -9.4, 7.4), 13),
    "wing_RR": ((-0.35, -0.5, 0.79), lambda: (-20.0, -9.4, 9.0), 13),
    "side_bay_R": ((-0.3, -1, 0.2), lambda: (-3.6, -8.6, 6.6), 12),
    "roof": ((-0.45, -0.5, 0.75), lambda: (2.6, -1.6, 10.9), 11),
    "cockpit": ((0.25, -1, 0.25), lambda: (23.0, -3.6, 5.6), 9),
    "hold": ((-0.35, -0.5, 0.79), lambda: (-17.2, -4.4, 11.2), 11),
}
LEFT = (-GC[0], -GC[1] * -1, GC[2]) if False else (-math.cos(math.radians(35)) * math.cos(math.radians(45)), math.cos(math.radians(35)) * math.sin(math.radians(45)), math.sin(math.radians(35)))

if MODE == "parked":
    # parked ship for the pre-drawn path: transparent painted sprite at the game camera + front/back height maps,
    # and a top-down walk/contact height map (0.1 m per pixel). No people (the game draws its own).
    for liv in [a for a in sys.argv[2:] if a in art_look.LIVERIES] or ["factory", "trader"]:
        ship(liv, 0)
        for o in [o for o in bpy.data.objects if o.get("person")]: bpy.data.objects.remove(o, do_unlink=True)
        shoot(f"P14_{liv}", GC, (-1.5, 0, 5.0), 78, 1600, 1130, alpha=True, heights=(0.0, 16.0))
    cam.location = (-1.5, 0, 200); cam.rotation_euler = (0, 0, 0); cd.ortho_scale = 72
    sc.render.resolution_x, sc.render.resolution_y = 720, 720
    height_maps(f"{OUT}/P14_walk_top.png", 0.0, 16.0)

if MODE == "levels":
    # every zone at the same level in one build (zones are independent in space), close-ups per zone + whole ship from both sides
    livs = {1: "factory", 2: "trader", 3: "trader"}
    for lv in [int(a) for a in sys.argv[2:] if a.isdigit()] or [1, 2, 3]:
        ship(livs[lv], 0, zones={z: lv for z in dm.ZONES})
        whole(f"L14_{lv}_whole"); shoot(f"L14_{lv}_left", LEFT, (-1.5, 0, 5.0), 78, 1600, 1130)
        for z, (d, tg, osz) in ZSHOT.items(): shoot(f"L14_{lv}_{z}", d, W(tg()), osz, 1400, 1000)
if MODE == "mixes":
    for i, (name, zs) in enumerate(dm.MIXES.items()):
        left = any(dm.ZONES[z]["side"] == "L" for z in zs)
        ship("trader" if i % 2 else "factory", 0, zones=zs)
        shoot(f"X14_{i}", LEFT if left else GC, (-1.5, 0, 5.0), 78, 1600, 1130)
    for st in (2, 3):
        ship("trader", st, "space"); space_shots(f"S14_{st}")
if MODE == "nose":
    ship("factory", 0, zones={"cockpit": 3}); shoot("N14_nose", (0.1, -1, 0.25), W((22.4, -3.6, 4.6)), 7, 1400, 1000)
    ship("factory", 0, xray=True); shoot("N14_xray", (0.35, -0.85, 0.4), W((20.0, -1.0, 5.0)), 16, 1400, 1000)

# landing / kneel / ramp video with the round 13 art: build the ship ONCE, then move it per frame
# (pods tilt with their art, kneel + lift move everything, only legs / gear doors / ramp are rebuilt).
FPS = 12
def _ease(t): return t * t * (3 - 2 * t)
def _ph(t, t0, t1): return _ease(min(1.0, max(0.0, (t - t0) / (t1 - t0))))
def land_state(t):
    """flight -> hover tilt while descending, gear out, touchdown, pods swing level, kneel, door up + ramp down (same as round 10)."""
    tl = _ph(t, 0.5, 4.0) - _ph(t, 15.0, 18.0)
    g = 1.0 - 0.18 * _ph(t, 4.0, 5.0) - 0.82 * _ph(t, 5.0, 10.0)
    z = 10.0 - 5.5 * _ph(t, 0.0, 10.0) - 4.7 * _ph(t, 10.0, 14.0)
    if t > 14.0:
        u = t - 14.0; z = -0.2 * math.exp(-2.2 * u) * math.cos(4.5 * u)
    k = _ph(t, 18.5, 22.0); r = 1.0 - _ph(t, 22.5, 29.5)
    burn = (3.0 + 4.0 * _ph(t, 0.5, 4.0)) * (1.0 - _ph(t, 14.0, 16.5))   # fiery burners: flight 3 -> hover 7 -> spool down
    return g, z, r, k, tl, burn

if MODE == "anim":
    import shutil
    which = sys.argv[2] if len(sys.argv) > 2 else "ship"
    liv = next((a for a in sys.argv if a in art_look.LIVERIES), "trader")
    nums = [int(a) for a in sys.argv[3:] if a.isdigit()]
    T = 31.0; N = int(T * FPS); first = 0 if which == "ship" else int(15.0 * FPS)    # stern: touchdown -> ramp down
    lo = max(first, nums[0] if nums else first); hi = nums[1] if len(nums) > 1 else N
    od = f"{OUT}/a14_{which}"; os.makedirs(od, exist_ok=True)
    if "gpu" in sys.argv: sc.cycles.samples = 28
    rx, ry = (1000, 708) if which == "ship" else (900, 640)
    clear(); space(False)
    a2.build(0.0, 0.0, ramp_pose=1.0, kneel=0.0, tilt=0.0)
    art.apply(liv, 0, landed=True, glow=0.0, blue=0.0)
    for m in list(bpy.data.materials): paint_look.rebuild(m)
    lines(rx)
    is_dyn = lambda o: o.name.startswith(("LEG_", "RAMP")) or "_door" in o.name
    for o in [o for o in bpy.data.objects if is_dyn(o)]: bpy.data.objects.remove(o, do_unlink=True)
    from mathutils import Matrix
    T0 = Matrix.Translation((0, 0, -a2.LIFT))
    body = [(o, T0 @ o.matrix_world.copy()) for o in bpy.data.objects if o.name not in KEEP and o.parent is None]
    people()
    PB = kit.palette(); PB.update({k: bpy.data.materials[k] for k in ("paint", "olive", "gun")}); glow = bpy.data.materials["nozglow"].node_tree.nodes["Principled BSDF"].inputs["Emission Strength"]
    prev_key, prev_png = None, None
    for i in range(lo, min(hi, N)):
        p, z, rp, kn, tl, burn = land_state(i / FPS)
        key = tuple(round(v, 4) for v in (p, z, rp, kn, tl, burn))
        dst = f"{od}/{i:04d}.png"
        if os.path.exists(dst) and "redo" not in sys.argv:
            prev_key, prev_png = key, dst; print("frame", i, "(exists)", flush=True); continue
        if i > lo and key == prev_key:
            shutil.copy(prev_png, dst); print("frame", i, "(held)", flush=True); continue
        prev_key, prev_png = key, dst
        for o in [o for o in bpy.data.objects if is_dyn(o)]: bpy.data.objects.remove(o, do_unlink=True)
        for me in list(bpy.data.meshes):
            if me.users == 0: bpy.data.meshes.remove(me)
        M = a2.kneel_matrix(kn) if kn > 0 else Matrix.Identity(4); Tz = Matrix.Translation((0, 0, a2.LIFT + z))
        for o, b in body:
            R = a2.pod_matrix(art.HOST.get(o.name, o.name), tl)
            o.matrix_world = M @ Tz @ (R @ b if R is not None else b)
        Mk = M if kn > 0 else None
        a2.bay_doors(PB, min(1.0, max(0.0, (1 - p) / 0.18)), a2.LIFT + z, Mk)
        a2.legs(PB, min(1.0, p / 0.82), z, 0.0, Mk)
        a2.ramp(PB, rp, z, Mk)
        for o in bpy.data.objects:
            if is_dyn(o):
                for ms in o.material_slots:
                    if ms.material: paint_look.rebuild(ms.material)
        glow.default_value = burn
        if which == "ship": shoot(None, GC, (-1.5, 0, 7.5), 84, rx, ry, path=dst)
        else: shoot(None, (-0.55, -0.72, 0.42), (-24.5, 0, 5.0), 34, rx, ry, path=dst)
        print("frame", i, flush=True)

if MODE == "heads":
    # 16 flight headings: gear up, ramp shut, burners lit; transparent painted sprites, same sun in screen space,
    # each with front + back height maps (heightmap RULE). Heading h = nose turned 22.5 h deg counter-clockwise from the landing heading.
    liv = next((a for a in sys.argv if a in art_look.LIVERIES), "trader")
    od = f"{OUT}/heads14_{liv}"; os.makedirs(od, exist_ok=True)
    clear(); space(False)
    a2.build(1.0, 0.0, ramp_pose=1.0, tilt=0.0)
    art.apply(liv, 0, landed=False, glow=5.0, blue=0.6)
    for m in list(bpy.data.materials): paint_look.rebuild(m)
    lines(900)
    s0 = sun.rotation_euler.copy()
    only = next((int(a[2:]) for a in sys.argv if a.startswith("h=")), None)
    for h in (range(16) if only is None else [only]):
        a = math.radians(22.5 * h)
        sun.rotation_euler = s0.copy(); sun.rotation_euler.z = s0.z - a
        shoot(None, GC, (-1.0, 0, 6.5), 74, 900, 900, spin=-a, alpha=True, path=f"{od}/h{h:02d}.png", heights=(0.0, 16.0))
        print("heading", h, flush=True)
    sun.rotation_euler = s0

print("DONE", MODE, flush=True)
