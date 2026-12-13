# Brask bake for the game (round 16): one UV atlas + baked crease shadows, so the game can shade the ship like the stills.
#   blender -b -P bake.py -- <export dir> [size=2048] [samples=16] [gpu] [noexport]      (or: python bake.py with the bpy module)
# Reads   <dir>/brask_export_scene.blend + <dir>/brask_export.json   (both written by export.py)
# Writes  <dir>/brask.glb          the same ship, now with TEXCOORD_0 (atlas) on the skins and COLOR_0 on the small parts
#         <dir>/brask_bake.png     the atlas, 8 bit, linear:  R = form shadow  (ambient occlusion, rays up to 3.5 m)
#                                                             G = crease dirt  (ambient occlusion, rays up to 0.45 m)
#                                                             B = flatness     (1 on flat skin, lower within ~7 cm of a convex edge)
#         <dir>/brask_export.json  gains a "bake" block
# What is baked where:
#   skins  (plates, hull, pods, wings: big faces)    -> atlas texels through the UVs
#   small parts (cables, pipes, frames, bolts ...)   -> vertex colours (R form, G crease), no UVs: they would eat the atlas
#   glass, burner glow, livery stencils              -> nothing (the game treats them as open, unshadowed)
# Paint, wear, seams and damage marks are NOT baked: the game shader draws them live (art_look.py recipe), so every
# livery and every damage mix keeps working. Only light that depends on the shape is baked.
# States: a part is baked with the parts that are shown with it. L0 = clean ship; L2 and L3 = every zone at that level
# (zones barely shade each other); OPEN = every service panel open. L1 uses the L0 mesh (same shape, decals only).
import sys, os, json, math, time
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
OUT = next((a for a in argv if "=" not in a and a not in ("gpu", "noexport", "packonly")), os.path.join(HERE, "out_export"))
ARG = dict(a.split("=", 1) for a in argv if "=" in a)
SIZE = int(ARG.get("size", 2048)); SAMPLES = int(ARG.get("samples", 16)); AO_SAMPLES = int(ARG.get("ao", 16))
D_FORM, D_CAV, D_EDGE = 3.5, 0.45, 0.07
SKIN_FACE = 0.012        # m2: meshes with a larger average face go to the atlas, smaller ones to vertex colours
NO_BAKE_MATS = ("glass", "glow_fire", "glow_blue")
VERTEX_MATS = ("frame_al", "frame", "cable", "tray", "valve", "o2bottle", "zone_accent", "baremetal")   # always vertex colours (many small faces)
INTERIOR_MATS = ("deck", "cabin", "crate", "crate2", "heatshield", "primer", "seatpad")   # seen only through holes or glass: fewer texels
INTERIOR_SCALE = 0.35
ENC_DIST = 4.0           # m: a face whose view is blocked this close in (nearly) every direction counts as closed in
PAD = 2                  # texels of border round every island
import bpy, bmesh
import numpy as np
from mathutils import Vector

def log(*a): print("[bake]", *a, flush=True)

# ---------------------------------------------------------------- UVs: our own flat projections (true scale, no stretch surprises)
_D = [(1, 0, 0), (0, 1, 0), (0, 0, 1), (1, 1, 0), (1, -1, 0), (1, 0, 1), (1, 0, -1), (0, 1, 1), (0, 1, -1)]
DIRS = np.array([np.array(d, 'f') / np.linalg.norm(d) * s for d in _D for s in (1, -1)], 'f')   # 18 directions, normals within 36 deg
def _basis(d):
    ref = np.array((0, 0, 1), 'f') if abs(d[2]) < 0.9 else np.array((1, 0, 0), 'f')
    u = np.cross(ref, d); u /= np.linalg.norm(u); return u, np.cross(d, u)
BASIS = [_basis(d) for d in DIRS]
TILE = 6.0   # m: bigger patches are cut into tiles so they pack well (the bake is per texel in 3D, so tile joins do not show)

def unwrap(objs, matname, scale_of, ref, enc):
    """islands for every face that is not already in `ref` (same face of an earlier mesh: reuse its texels).
    returns (islands, per-object loop uv arrays in METRES with island ids). ref: face key -> {vertex key: (island, u, v)}"""
    islands = []   # dict(w, h, scale) in metres; placed later
    per = {}
    for o in objs:
        me = o.data; mw = np.array(o.matrix_world, 'f'); nv = len(me.vertices); nl = len(me.loops); npoly = len(me.polygons)
        co = np.empty(nv * 3, 'f'); me.vertices.foreach_get("co", co); co = co.reshape(-1, 3) @ mw[:3, :3].T + mw[:3, 3]
        lv = np.empty(nl, 'i'); me.loops.foreach_get("vertex_index", lv)
        ls = np.empty(npoly, 'i'); me.polygons.foreach_get("loop_start", ls); lt = np.empty(npoly, 'i'); me.polygons.foreach_get("loop_total", lt)
        nr = np.empty(npoly * 3, 'f'); me.polygons.foreach_get("normal", nr); nr = nr.reshape(-1, 3) @ mw[:3, :3].T
        ar = np.empty(npoly, 'f'); me.polygons.foreach_get("area", ar)
        vk = [tuple(k) for k in np.round(co * 1000).astype(np.int64)]
        mat = matname[o.name]; sc_ = scale_of(o); en = enc[o.name]
        luv = np.zeros((nl, 2), 'f'); lid = np.full(nl, -1, 'i')    # island id per loop, uv in metres inside the island
        fd = np.argmax(nr @ DIRS.T, axis=1)
        new = np.ones(npoly, bool); fkeys = [None] * npoly
        for f in range(npoly):
            vs = lv[ls[f]:ls[f] + lt[f]]; key = (mat, tuple(sorted(vk[v] for v in vs))); fkeys[f] = key
            r = ref.get(key)
            if r is not None:
                new[f] = False
                for i, v in enumerate(vs):
                    isl, u, w = r[vk[v]]; lid[ls[f] + i] = isl; luv[ls[f] + i] = (u, w)
        # connected patches of new faces with the same projection
        par = list(range(npoly))
        def fd_(a):
            while par[a] != a: par[a] = par[par[a]]; a = par[a]
            return a
        edge = {}
        for f in np.nonzero(new)[0]:
            vs = lv[ls[f]:ls[f] + lt[f]]
            for i in range(len(vs)):
                e = (vk[vs[i]], vk[vs[i - 1]]); e = e if e[0] < e[1] else (e[1], e[0])
                g = edge.get(e)
                if g is None: edge[e] = f
                elif fd[g] == fd[f] and en[g] == en[f]: par[fd_(g)] = fd_(f)
        groups = {}
        for f in np.nonzero(new)[0]:
            d = fd[f]; u, w = BASIS[d]; vs = lv[ls[f]:ls[f] + lt[f]]; p = co[vs]; pu, pw = p @ u, p @ w
            cell = (int(math.floor(pu.mean() / TILE)), int(math.floor(pw.mean() / TILE)))
            groups.setdefault((fd_(f), cell), []).append((f, pu, pw))
        for (_, cell), fl in groups.items():
            u0 = min(float(pu.min()) for _, pu, _ in fl); u1 = max(float(pu.max()) for _, pu, _ in fl)
            w0 = min(float(pw.min()) for _, _, pw in fl); w1 = max(float(pw.max()) for _, _, pw in fl)
            rot = (w1 - w0) > (u1 - u0)   # lay the long side along the shelf
            iid = len(islands); islands.append(dict(w=(w1 - w0) if rot else (u1 - u0), h=(u1 - u0) if rot else (w1 - w0),
                                                    scale=min(sc_, INTERIOR_SCALE) if en[fl[0][0]] else sc_,
                                                    area=float(sum(ar[f] for f, _, _ in fl))))
            for f, pu, pw in fl:
                a_, b_ = (pw - w0, pu - u0) if rot else (pu - u0, pw - w0)
                vs = lv[ls[f]:ls[f] + lt[f]]; entry = {}
                for i, v in enumerate(vs):
                    lid[ls[f] + i] = iid; luv[ls[f] + i] = (a_[i], b_[i]); entry[vk[v]] = (iid, float(a_[i]), float(b_[i]))
                ref[fkeys[f]] = entry
        per[o.name] = (lid, luv, bool(new.any()))
    return islands, per

def enclosed(objs, occluders):
    """per object: True for the faces that look into a closed space (inner side of a hull plate, ducts, bays): those get fewer texels."""
    from mathutils.bvhtree import BVHTree
    from mathutils import Vector
    vs = []; ps = []
    for o in occluders:
        me = o.data; mw = np.array(o.matrix_world, 'f'); co = np.empty(len(me.vertices) * 3, 'f'); me.vertices.foreach_get("co", co)
        co = co.reshape(-1, 3) @ mw[:3, :3].T + mw[:3, 3]; b = len(vs); vs.extend(map(tuple, co.tolist()))
        ps.extend([tuple(b + v for v in p.vertices) for p in me.polygons])
    tree = BVHTree.FromPolygons(vs, ps)
    res = {}
    for o in objs:
        me = o.data; mw = o.matrix_world; r3 = mw.to_3x3(); e = np.zeros(len(me.polygons), bool)
        for i, p in enumerate(me.polygons):
            n = (r3 @ p.normal).normalized(); c = mw @ p.center + n * 0.03
            t = n.orthogonal().normalized(); b = n.cross(t); hit = 0
            for d in [n] + [(n * 0.57 + (t * math.cos(a) + b * math.sin(a)) * 0.82) for a in (0.3, 1.35, 2.4, 3.45, 4.5, 5.55)]:
                if tree.ray_cast(c, d, ENC_DIST)[0] is not None: hit += 1
            e[i] = hit >= 6
        res[o.name] = e
    return res

def pack(islands, size, pad):
    """shelf packing; finds the texel density (texels per metre) that just fills the square. Sets x, y (texels) per island."""
    order = sorted(range(len(islands)), key=lambda i: -islands[i]["h"] * islands[i]["scale"])
    def run(d, place):
        x = y = 0; sh = 0
        for i in order:
            I = islands[i]; w = max(1, math.ceil(I["w"] * I["scale"] * d)) + 2 * pad; h = max(1, math.ceil(I["h"] * I["scale"] * d)) + 2 * pad
            if w > size: return False
            if x + w > size: x = 0; y += sh; sh = 0
            if y + h > size: return False
            if place: I["x"], I["y"] = x + pad, y + pad
            x += w; sh = max(sh, h)
        return True
    lo, hi = 0.5, 200.0
    for _ in range(40):
        mid = (lo + hi) / 2
        if run(mid, False): lo = mid
        else: hi = mid
    run(lo, True); return lo

def main():
    t0 = time.time()
    bpy.ops.wm.open_mainfile(filepath=os.path.join(OUT, "brask_export_scene.blend"))
    info = json.load(open(os.path.join(OUT, "brask_export.json")))
    sc = bpy.context.scene
    meshes = [o for o in bpy.data.objects if o.type == 'MESH' and o.parent is not None]
    grp = {o.name: o.parent.name for o in meshes}
    matname = {o.name: (o.data.materials[0].name if o.data.materials else "none") for o in meshes}

    # ------------------------------------------------------------ states: which groups are shown together
    Z = info["zones"]; P = info["panels"]
    def lvl(l): return [g for z in Z for g in Z[z]["groups"][str(l)]] + [g for z in Z for g in Z[z].get("ground", {}).get(str(l), [])]
    pz = {P[p]["zone"] for p in P}
    opened = [g for p in P for g in P[p]["groups"] + P[p].get("ground", [])]
    base = set(info["base"]) | {g for g in set(grp.values()) if g.startswith("base__")}
    states = [("L0", base | set(lvl(0)), base | set(lvl(0))), ("L1", base | set(lvl(1)), set(lvl(1))), ("L2", base | set(lvl(2)), set(lvl(2))),
              ("L3", base | set(lvl(3)), set(lvl(3))),
              ("OPEN", base | set(opened) | {g for z in Z if z not in pz for g in Z[z]["groups"]["0"]}, set(opened))]
    state_of = {}
    for name, vis, targets in states:
        for o in meshes:
            if grp[o.name] in targets and o.name not in state_of: state_of[o.name] = name

    # ------------------------------------------------------------ classify
    def stats(o):
        me = o.data; return len(me.polygons), sum(p.area for p in me.polygons)
    kind = {}
    for o in meshes:
        n, a = stats(o); g = grp[o.name]; m = matname[o.name]
        if m in NO_BAKE_MATS or g.startswith("livery_") or n == 0 or o.name not in state_of: kind[o.name] = "none"
        elif m in VERTEX_MATS or m.startswith(("pipe_", "wire_")) or a / n < SKIN_FACE or a < 0.3: kind[o.name] = "small"
        else: kind[o.name] = "skin"
    # small parts with the very same shape as their L0 mesh take its colours instead of a bake of their own
    twin = {}
    for o in meshes:
        if kind[o.name] != "small" or "_L0" in grp[o.name]: continue
        for l in ("_L1", "_L2", "_L3"):
            if l in o.name:
                t = bpy.data.objects.get(o.name.replace(l, "_L0"))
                if t is None or kind.get(t.name) != "small" or len(t.data.loops) != len(o.data.loops) or len(t.data.vertices) != len(o.data.vertices): continue
                a = np.empty(len(o.data.vertices) * 3, 'f'); b = np.empty_like(a)
                o.data.vertices.foreach_get("co", a); t.data.vertices.foreach_get("co", b)
                la = np.empty(len(o.data.loops), 'i'); lb = np.empty_like(la)
                o.data.loops.foreach_get("vertex_index", la); t.data.loops.foreach_get("vertex_index", lb)
                if np.abs(a - b).max() < 1e-4 and (la == lb).all(): twin[o.name] = t.name
    order = {n: i for i, (n, _, _) in enumerate(states)}
    skins = sorted([o for o in meshes if kind[o.name] == "skin"], key=lambda o: (order[state_of[o.name]], o.name))
    small = [o for o in meshes if kind[o.name] == "small" and o.name not in twin]
    log(f"{len(meshes)} meshes: {len(skins)} skins ({sum(stats(o)[1] for o in skins):.0f} m2, {sum(stats(o)[0] for o in skins)} faces), "
        f"{len(small)} small ({sum(stats(o)[0] for o in small)} faces), {len(twin)} twins, {sum(1 for k in kind.values() if k == 'none')} unbaked")

    # ------------------------------------------------------------ UVs
    t = time.time(); ref = {}
    l0 = [o for o in meshes if grp[o.name] in states[0][1] and matname[o.name] != "glass"]
    enc = enclosed(skins, l0)
    log(f"closed-in faces: {sum(float(sum(p.area for p, e in zip(o.data.polygons, enc[o.name]) if e)) for o in skins):.0f} m2 of the skins, in {time.time() - t:.0f} s")
    islands, per = unwrap(skins, matname, lambda o: INTERIOR_SCALE if matname[o.name] in INTERIOR_MATS else 1.0, ref, enc)
    if "packonly" in argv:
        bb = sum(I["w"] * I["h"] * I["scale"] ** 2 for I in islands); fa = sum(I["area"] * I["scale"] ** 2 for I in islands)
        log(f"{len(islands)} islands, face area (scaled) {fa:.0f} m2, bbox area {bb:.0f} m2")
        for lim in (0.02, 0.05, 0.1, 0.3, 1.0, 3.0, 99):
            sel = [I for I in islands if min(I["w"], I["h"]) < lim]
            log(f"  min side < {lim} m: {len(sel)} islands, {sum(I['area'] for I in sel):.0f} m2 faces, {sum(I['w']*I['h'] for I in sel):.0f} m2 bbox")
        for mat in sorted(set(matname[o.name] for o in skins)):
            ob = [o for o in skins if matname[o.name] == mat]
            log(f"  {mat}: {len(ob)} objs {sum(stats(o)[1] for o in ob):.0f} m2")
        for s_ in (1024, 2048, 4096):
            d = pack(islands, s_, PAD); log(f"  {s_}: {d:.1f} texels/m = {100/d:.1f} cm/texel, fill {fa*d*d/s_**2*100:.0f} %")
        return
    tpm = pack(islands, SIZE, PAD)
    area = sum(I["area"] for I in islands); used = sum(I["area"] * (I["scale"] * tpm) ** 2 for I in islands) / SIZE ** 2
    for o in skins:
        lid, luv, _ = per[o.name]; me = o.data
        while me.uv_layers: me.uv_layers.remove(me.uv_layers[0])
        me.uv_layers.new(name="UVMap")
        sc_ = np.array([islands[i]["scale"] for i in lid], 'f') * tpm
        x = np.array([islands[i]["x"] for i in lid], 'f'); y = np.array([islands[i]["y"] for i in lid], 'f')
        uv = np.stack([(x + luv[:, 0] * sc_) / SIZE, (y + luv[:, 1] * sc_) / SIZE], -1)
        me.uv_layers[0].data.foreach_set("uv", uv.ravel().astype('f'))
    bake_skins = [o for o in skins if per[o.name][2]]
    log(f"UVs in {time.time() - t:.0f} s: {len(islands)} islands, {area:.0f} m2 of own surface ({sum(stats(o)[1] for o in skins) - area:.0f} m2 share texels), "
        f"{tpm:.1f} texels per metre ({100 / tpm:.1f} cm per texel) at {SIZE} px, {used * 100:.0f} % of the texels used; {len(bake_skins)} of {len(skins)} skins need a bake")

    # ------------------------------------------------------------ bake material: three ambient occlusion probes as emission
    sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.cycles.samples = SAMPLES; sc.cycles.use_denoising = False
    if "gpu" in argv:
        try:
            pr = bpy.context.preferences.addons["cycles"].preferences; pr.compute_device_type = 'OPTIX'; pr.get_devices()
            for d in pr.devices: d.use = (d.type == 'OPTIX')
            sc.cycles.device = 'GPU'; log("GPU", [d.name for d in pr.devices if d.use])
        except Exception as e: log("GPU setup failed", e)
    bm_ = bpy.data.materials.new("BAKE"); bm_.use_nodes = True; nt = bm_.node_tree
    for n in list(nt.nodes): nt.nodes.remove(n)
    out = nt.nodes.new("ShaderNodeOutputMaterial"); em = nt.nodes.new("ShaderNodeEmission"); cc = nt.nodes.new("ShaderNodeCombineColor")
    for i, (d, inside) in enumerate(((D_FORM, False), (D_CAV, False), (D_EDGE, True))):
        ao = nt.nodes.new("ShaderNodeAmbientOcclusion"); ao.samples = AO_SAMPLES; ao.inside = inside; ao.only_local = False
        ao.inputs["Distance"].default_value = d; nt.links.new(ao.outputs["AO"], cc.inputs[i])
    nt.links.new(cc.outputs[0], em.inputs["Color"]); nt.links.new(em.outputs[0], out.inputs[0])
    tex = nt.nodes.new("ShaderNodeTexImage"); nt.nodes.active = tex; tex.select = True
    def image(name):
        im = bpy.data.images.new(name, SIZE, SIZE, alpha=True, float_buffer=True, is_data=True)
        im.colorspace_settings.name = 'Non-Color'; im.pixels.foreach_set(np.zeros(SIZE * SIZE * 4, 'f')); return im
    imgA, imgB = image("bakeA"), image("bakeB")
    def only(objs, active=None):
        bpy.ops.object.select_all(action='DESELECT')
        for o in objs: o.select_set(True)
        bpy.context.view_layer.objects.active = active or objs[0]
    for o in small:
        me = o.data
        while me.color_attributes: me.color_attributes.remove(me.color_attributes[0])
        ca = me.color_attributes.new("Col", 'FLOAT_COLOR', 'CORNER'); me.color_attributes.active_color = ca; me.color_attributes.render_color_index = 0
    keep = {o.name: o.data.materials[0] for o in meshes if o.data.materials}
    for o in bake_skins + small: o.data.materials[0] = bm_
    bk = sc.render.bake; bk.use_clear = False; bk.margin = 0; bk.use_selected_to_active = False

    # ------------------------------------------------------------ bake state by state; the first state to fill a texel keeps it
    final = np.full((SIZE, SIZE, 3), -1.0, 'f')
    def grab(im):
        a = np.empty(SIZE * SIZE * 4, 'f'); im.pixels.foreach_get(a); return a.reshape(SIZE, SIZE, 4)
    blank = np.full(SIZE * SIZE * 4, -1.0, 'f')
    for name, vis, targets in states:
        ts = [o for o in bake_skins if state_of[o.name] == name]; tv = [o for o in small if state_of[o.name] == name]
        if not ts and not tv: continue
        t = time.time()
        for o in meshes: o.hide_render = not (grp[o.name] in vis and matname[o.name] != "glass")
        if ts:
            imgA.pixels.foreach_set(blank); tex.image = imgA; bk.target = 'IMAGE_TEXTURES'; only(ts); bpy.ops.object.bake(type='EMIT')
        if tv:
            bk.target = 'VERTEX_COLORS'; only(tv); bpy.ops.object.bake(type='EMIT')
        if ts:   # edges: only the skins themselves count (frames and pipes behind a plate are not its edges)
            for o in meshes: o.hide_render = o.hide_render or kind[o.name] != "skin"
            imgB.pixels.foreach_set(blank); tex.image = imgB; bk.target = 'IMAGE_TEXTURES'; only(ts); bpy.ops.object.bake(type='EMIT')
            A = grab(imgA); B = grab(imgB); got = (A[..., 0] >= 0) & (B[..., 2] >= 0) & (final[..., 0] < 0)
            final[got] = np.stack([A[..., 0], A[..., 1], B[..., 2]], -1)[got]
        log(f"state {name}: {len(ts)} skins + {len(tv)} small parts baked in {time.time() - t:.0f} s")
    for o in meshes: o.hide_render = False
    for o in meshes:
        if o.name in keep: o.data.materials[0] = keep[o.name]

    # ------------------------------------------------------------ atlas: smooth a little, fill the gaps round the islands
    m = final[..., 0] >= 0; cover = float(m.mean()); rgb = np.clip(final, 0, 1); rgb[~m] = 0
    def box3(a):   # 3x3 sum
        p = np.pad(a, [(1, 1), (1, 1)] + [(0, 0)] * (a.ndim - 2), mode='constant')
        return sum(p[1 + dy:1 + dy + a.shape[0], 1 + dx:1 + dx + a.shape[1]] for dy in (-1, 0, 1) for dx in (-1, 0, 1))
    # a light smoothing inside the islands (the painted look wants soft shadow shapes, and it hides the last sampling grain)
    w = m.astype('f'); s = box3(rgb * w[..., None]); c = box3(w)
    sm = np.where(c[..., None] > 0, s / np.maximum(c[..., None], 1e-6), 0)
    rgb = np.where(m[..., None], 0.5 * rgb + 0.5 * sm, 0)
    for _ in range(16):   # push the island borders outwards so filtering and mip maps never pick up empty texels
        w = m.astype('f'); s = box3(rgb * w[..., None]); c = box3(w); grow = (~m) & (c > 0)
        rgb[grow] = s[grow] / c[grow][:, None]; m = m | grow
    rgb[~m] = 1.0
    png = bpy.data.images.new("brask_bake", SIZE, SIZE, alpha=False, is_data=True); png.colorspace_settings.name = 'Non-Color'
    px = np.ones((SIZE, SIZE, 4), 'f'); px[..., :3] = rgb; png.pixels.foreach_set(px.ravel())
    png.filepath_raw = os.path.join(OUT, "brask_bake.png"); png.file_format = 'PNG'; png.save()
    log(f"atlas saved: {cover * 100:.0f} % of the texels baked")

    # ------------------------------------------------------------ twins take the colours of their L0 mesh
    for n, tn in twin.items():
        o, t_ = bpy.data.objects[n], bpy.data.objects[tn]
        while o.data.color_attributes: o.data.color_attributes.remove(o.data.color_attributes[0])
        ca = o.data.color_attributes.new("Col", 'FLOAT_COLOR', 'CORNER'); col = np.empty(len(t_.data.loops) * 4, 'f')
        t_.data.color_attributes[0].data.foreach_get("color", col); ca.data.foreach_set("color", col)
        o.data.color_attributes.active_color = ca; o.data.color_attributes.render_color_index = 0
    # small parts: keep R (form) and G (crease), B = 1, alpha = 1
    for o in small + [bpy.data.objects[n] for n in twin]:
        ca = o.data.color_attributes[0]; col = np.empty(len(o.data.loops) * 4, 'f'); ca.data.foreach_get("color", col)
        col = col.reshape(-1, 4); col[:, 2] = 1.0; col[:, 3] = 1.0; ca.data.foreach_set("color", np.clip(col, 0, 1).ravel())

    info["bake"] = dict(file="brask_bake.png", size=SIZE, texels_per_m=round(tpm, 1), samples=SAMPLES * AO_SAMPLES,
                        channels=dict(R=f"form shadow: ambient occlusion, rays up to {D_FORM} m", G=f"crease dirt: ambient occlusion, rays up to {D_CAV} m",
                                      B=f"flatness: 1 on flat skin, lower within about {D_EDGE * 100:.0f} cm of a convex edge"),
                        skins=dict(meshes=len(skins), islands=len(islands), source="TEXCOORD_0 into the atlas; faces that also exist in the L0 mesh share its texels"),
                        small_parts=dict(meshes=len(small) + len(twin), source="COLOR_0 (linear): R form shadow, G crease dirt"),
                        unbaked="glass, glow_fire, glow_blue, livery_* groups: no UVs and no colours (treat as 1, 1, 1)",
                        states="L0 clean; L1 = L0 mesh; L2 / L3 with every zone at that level; OPEN with every service panel open; no ground in the bake")
    json.dump(info, open(os.path.join(OUT, "brask_export.json"), "w"), indent=1)
    if "noexport" not in argv:
        glb = os.path.join(OUT, "brask.glb")
        bpy.ops.export_scene.gltf(filepath=glb, export_format='GLB', export_yup=True, export_apply=True, export_extras=True,
                                  export_materials='EXPORT', use_visible=False, export_texcoords=True, export_vertex_color='ACTIVE',
                                  export_all_vertex_colors=False, export_active_vertex_color_when_no_material=True)
        log(f"wrote {glb} ({os.path.getsize(glb) / 1e6:.1f} MB)")
    log(f"done in {time.time() - t0:.0f} s")

if __name__ == "__main__" or "--" in sys.argv: main()
