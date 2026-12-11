# "Painted + thin lines" look (locked 2026-12-11): real material colours with paint mottling, grime, chipped edges,
# warm sun vs cool sky, painted pad + sand, thin dark-warm Freestyle lines laid over a light Kuwahara paint pass.
import bpy, math
from mathutils import Vector

WARM_INK = (0.12, 0.085, 0.065)
PAINTED = {"paint", "olive", "cowl", "hull", "plate", "orange", "gun"}   # get chips + rust streaks
SKIP = {"glass", "window", "gnd", "sand", "pad", "padline", "padline2", "padrim", "holdout_all", "nozglow"}
RECOL = {"paint": (0.63, 0.61, 0.56), "olive": (0.31, 0.33, 0.23), "gun": (0.24, 0.25, 0.27), "cowl": (0.68, 0.67, 0.63), "hull": (0.52, 0.52, 0.51)}

def _n(nt, t, loc=(0, 0)):
    n = nt.nodes.new(t); n.location = loc; return n

def rebuild(m):
    if m.name in SKIP or not m.use_nodes or m.get("painted"): return
    m["painted"] = 1
    nt = m.node_tree; p = nt.nodes.get("Principled BSDF")
    if p is None: return
    base = RECOL.get(m.name, tuple(p.inputs["Base Color"].default_value)[:3])
    L = nt.links
    tc = _n(nt, "ShaderNodeTexCoord")
    # 1) paint mottling: large soft noise, +-8 %
    nz = _n(nt, "ShaderNodeTexNoise"); nz.inputs["Scale"].default_value = 0.35; nz.inputs["Detail"].default_value = 4
    L.new(tc.outputs["Object"], nz.inputs["Vector"])
    mot = _n(nt, "ShaderNodeMix"); mot.data_type = 'RGBA'
    mot.inputs[6].default_value = (*[c * 0.86 for c in base], 1); mot.inputs[7].default_value = (*[min(1, c * 1.07) for c in base], 1)
    L.new(nz.outputs["Fac"], mot.inputs[0]); col = mot.outputs[2]
    # 1b) panel breakup: triplanar rectangular panels (per-panel tint + thin dark seams)
    sx = _n(nt, "ShaderNodeSeparateXYZ"); L.new(tc.outputs["Object"], sx.inputs[0])
    geo = _n(nt, "ShaderNodeNewGeometry"); sn_ = _n(nt, "ShaderNodeSeparateXYZ"); L.new(geo.outputs["Normal"], sn_.inputs[0])
    def brick(a, b, w, h, off):
        cx = _n(nt, "ShaderNodeCombineXYZ"); L.new(sx.outputs[a], cx.inputs[0]); L.new(sx.outputs[b], cx.inputs[1])
        cx.inputs[2].default_value = off
        br = _n(nt, "ShaderNodeTexBrick"); br.offset = 0.5; br.squash = 1.0
        br.inputs["Scale"].default_value = 1.0; br.inputs["Mortar Size"].default_value = 0.028; br.inputs["Mortar Smooth"].default_value = 0.2
        br.inputs["Brick Width"].default_value = w; br.inputs["Row Height"].default_value = h; br.inputs["Bias"].default_value = 0.0
        br.inputs["Color1"].default_value = (1, 1, 1, 1); br.inputs["Color2"].default_value = (0.86, 0.86, 0.85, 1)
        br.inputs["Mortar"].default_value = (0.30, 0.27, 0.25, 1)
        cx2 = _n(nt, "ShaderNodeVectorMath"); cx2.operation = 'ADD'; L.new(cx.outputs[0], cx2.inputs[0]); cx2.inputs[1].default_value = (off, off * 0.7, 0)
        L.new(cx2.outputs[0], br.inputs["Vector"]); return br.outputs["Color"]
    side = brick(0, 2, 2.9, 1.45, 0.37); top = brick(0, 1, 2.9, 1.9, 1.11); end = brick(1, 2, 1.9, 1.45, 0.73)
    def absstep(i):
        ab = _n(nt, "ShaderNodeMath"); ab.operation = 'ABSOLUTE'; L.new(sn_.outputs[i], ab.inputs[0])
        st = _n(nt, "ShaderNodeMath"); st.operation = 'GREATER_THAN'; st.inputs[1].default_value = 0.62; L.new(ab.outputs[0], st.inputs[0]); return st.outputs[0]
    m1 = _n(nt, "ShaderNodeMix"); m1.data_type = 'RGBA'; L.new(absstep(0), m1.inputs[0]); L.new(side, m1.inputs[6]); L.new(end, m1.inputs[7])
    m2 = _n(nt, "ShaderNodeMix"); m2.data_type = 'RGBA'; L.new(absstep(2), m2.inputs[0]); L.new(m1.outputs[2], m2.inputs[6]); L.new(top, m2.inputs[7])
    pm = _n(nt, "ShaderNodeMix"); pm.data_type = 'RGBA'; pm.blend_type = 'MULTIPLY'; pm.inputs[0].default_value = 1.0
    L.new(col, pm.inputs[6]); L.new(m2.outputs[2], pm.inputs[7]); col = pm.outputs[2]
    # 2) vertical grime streaks
    mp = _n(nt, "ShaderNodeMapping"); mp.inputs["Scale"].default_value = (1.6, 1.6, 0.12)
    L.new(tc.outputs["Object"], mp.inputs["Vector"])
    sn = _n(nt, "ShaderNodeTexNoise"); sn.inputs["Scale"].default_value = 2.2; sn.inputs["Detail"].default_value = 6
    L.new(mp.outputs[0], sn.inputs["Vector"])
    sr = _n(nt, "ShaderNodeMapRange"); sr.inputs["From Min"].default_value = 0.5; sr.inputs["From Max"].default_value = 0.75
    sr.inputs["To Max"].default_value = 0.34; L.new(sn.outputs["Fac"], sr.inputs["Value"])
    gm = _n(nt, "ShaderNodeMix"); gm.data_type = 'RGBA'; gm.blend_type = 'MULTIPLY'
    gm.inputs[7].default_value = (0.55, 0.47, 0.38, 1); L.new(sr.outputs[0], gm.inputs[0]); L.new(col, gm.inputs[6]); col = gm.outputs[2]
    if m.name in PAINTED:
        # 3) chipped paint: small noise islands show bare worn metal
        cn = _n(nt, "ShaderNodeTexNoise"); cn.inputs["Scale"].default_value = 3.2; cn.inputs["Detail"].default_value = 8
        cn.inputs["Roughness"].default_value = 0.65; L.new(tc.outputs["Object"], cn.inputs["Vector"])
        cr = _n(nt, "ShaderNodeMapRange"); cr.inputs["From Min"].default_value = 0.60; cr.inputs["From Max"].default_value = 0.63
        L.new(cn.outputs["Fac"], cr.inputs["Value"])
        ch = _n(nt, "ShaderNodeMix"); ch.data_type = 'RGBA'; ch.inputs[7].default_value = (0.42, 0.41, 0.39, 1)
        L.new(cr.outputs[0], ch.inputs[0]); L.new(col, ch.inputs[6]); col = ch.outputs[2]
        # 4) faint rust runs
        rm = _n(nt, "ShaderNodeMapping"); rm.inputs["Scale"].default_value = (5.0, 5.0, 0.25); rm.inputs["Location"].default_value = (3.1, 7.7, 1.3)
        L.new(tc.outputs["Object"], rm.inputs["Vector"])
        rn = _n(nt, "ShaderNodeTexNoise"); rn.inputs["Scale"].default_value = 1.4; rn.inputs["Detail"].default_value = 3
        L.new(rm.outputs[0], rn.inputs["Vector"])
        rr = _n(nt, "ShaderNodeMapRange"); rr.inputs["From Min"].default_value = 0.68; rr.inputs["From Max"].default_value = 0.8
        rr.inputs["To Max"].default_value = 0.45; L.new(rn.outputs["Fac"], rr.inputs["Value"])
        rs = _n(nt, "ShaderNodeMix"); rs.data_type = 'RGBA'; rs.inputs[7].default_value = (0.52, 0.30, 0.16, 1)
        L.new(rr.outputs[0], rs.inputs[0]); L.new(col, rs.inputs[6]); col = rs.outputs[2]
    # 5) crevice dirt from ambient occlusion
    ao = _n(nt, "ShaderNodeAmbientOcclusion"); ao.samples = 4; ao.only_local = True; ao.inputs["Distance"].default_value = 0.6
    ar = _n(nt, "ShaderNodeMapRange"); ar.inputs["From Min"].default_value = 0.35; ar.inputs["From Max"].default_value = 1.0
    ar.inputs["To Min"].default_value = 0.55; L.new(ao.outputs["AO"], ar.inputs["Value"])
    dm = _n(nt, "ShaderNodeMix"); dm.data_type = 'RGBA'; dm.blend_type = 'MULTIPLY'; dm.inputs[0].default_value = 1.0
    dm.inputs[7].default_value = (1, 1, 1, 1)
    # factor = 1 - ar -> multiply toward warm dark
    inv = _n(nt, "ShaderNodeMath"); inv.operation = 'SUBTRACT'; inv.inputs[0].default_value = 1.0; L.new(ar.outputs[0], inv.inputs[1])
    dk = _n(nt, "ShaderNodeMix"); dk.data_type = 'RGBA'; dk.inputs[7].default_value = (0.16, 0.12, 0.09, 1)
    L.new(inv.outputs[0], dk.inputs[0]); L.new(col, dk.inputs[6]); col = dk.outputs[2]
    L.new(col, p.inputs["Base Color"])
    p.inputs["Roughness"].default_value = max(0.55, p.inputs["Roughness"].default_value)

def _flat_mat(name, col, rough=0.95):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name); m.use_nodes = True
    p = m.node_tree.nodes.get("Principled BSDF"); p.inputs["Base Color"].default_value = (*col, 1)
    p.inputs["Roughness"].default_value = rough; return m, p

def ground(coll, size=420, pad=True):
    """painted desert sand + an octagon landing pad with panel joints and a white ring."""
    import bmesh
    objs = []
    def mk(name, bm, m):
        me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free(); o = bpy.data.objects.new(name, me)
        coll.objects.link(o); me.materials.append(m); objs.append(o); return o
    # sand
    m, p = _flat_mat("sand", (0.66, 0.47, 0.33)); nt = m.node_tree
    tc = nt.nodes.new("ShaderNodeTexCoord"); nz = nt.nodes.new("ShaderNodeTexNoise"); nz.inputs["Scale"].default_value = 0.08
    nz.inputs["Detail"].default_value = 6; nt.links.new(tc.outputs["Object"], nz.inputs["Vector"])
    cr = nt.nodes.new("ShaderNodeValToRGB"); cr.color_ramp.elements[0].color = (0.56, 0.38, 0.26, 1); cr.color_ramp.elements[1].color = (0.74, 0.56, 0.40, 1)
    nt.links.new(nz.outputs["Fac"], cr.inputs[0]); nt.links.new(cr.outputs[0], p.inputs["Base Color"])
    bm = bmesh.new(); bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=size / 2); mk("sand", bm, m)
    if not pad: return objs
    def octo(r_x, r_y, c, z):
        pts = []
        for i in range(8):
            a = math.radians(22.5 + 45 * i); pts.append((math.cos(a) * r_x / math.cos(math.radians(22.5)), math.sin(a) * r_y / math.cos(math.radians(22.5)), z))
        return pts
    # rim (raised edge), pad top
    m, p = _flat_mat("padrim", (0.30, 0.30, 0.31))
    bm = bmesh.new(); top = [bm.verts.new(v) for v in octo(45, 35, 0, 0.01)]; bm.faces.new(top); mk("padrim", bm, m)
    m, p = _flat_mat("pad", (0.50, 0.49, 0.47)); nt = m.node_tree
    tc = nt.nodes.new("ShaderNodeTexCoord"); br = nt.nodes.new("ShaderNodeTexBrick")
    br.inputs["Scale"].default_value = 1 / 7.0; br.inputs["Mortar Size"].default_value = 0.012; br.offset = 0.0
    br.inputs["Color1"].default_value = (0.50, 0.49, 0.46, 1); br.inputs["Color2"].default_value = (0.46, 0.45, 0.43, 1)
    br.inputs["Mortar"].default_value = (0.27, 0.26, 0.25, 1); br.inputs["Brick Width"].default_value = 1.0; br.inputs["Row Height"].default_value = 1.0
    nt.links.new(tc.outputs["Object"], br.inputs["Vector"])
    nz = nt.nodes.new("ShaderNodeTexNoise"); nz.inputs["Scale"].default_value = 0.25; nz.inputs["Detail"].default_value = 6
    nt.links.new(tc.outputs["Object"], nz.inputs["Vector"])
    mx = nt.nodes.new("ShaderNodeMix"); mx.data_type = 'RGBA'; mx.blend_type = 'MULTIPLY'; mx.inputs[0].default_value = 0.35
    nt.links.new(br.outputs["Color"], mx.inputs[6]); nt.links.new(nz.outputs["Color"], mx.inputs[7]); nt.links.new(mx.outputs[2], p.inputs["Base Color"])
    bm = bmesh.new(); vs = [bm.verts.new(v) for v in octo(43.4, 33.4, 0, 0.02)]; bm.faces.new(vs); mk("pad", bm, m)
    # white ring + yellow edge band
    for name, (ro, ri), col, z in (("padline", (38.0, 37.3), (0.86, 0.84, 0.78), 0.04), ("padline2", (42.6, 42.0), (0.80, 0.62, 0.20), 0.04)):
        m, p = _flat_mat(name, col)
        bm = bmesh.new(); o_ = [bm.verts.new(v) for v in octo(ro, ro - 10, 0, z)]; i_ = [bm.verts.new(v) for v in octo(ri, ri - 10, 0, z)]
        for i in range(8):
            j = (i + 1) % 8; bm.faces.new((o_[i], o_[j], i_[j], i_[i]))
        mk(name, bm, m)
    return objs

def lights(sc, sun, warm=True):
    w = sc.world; bg = w.node_tree.nodes["Background"]
    bg.inputs[0].default_value = (0.58, 0.66, 0.84, 1); bg.inputs[1].default_value = 0.5
    sun.data.color = (1.0, 0.90, 0.78); sun.data.energy = 2.7; sun.data.angle = math.radians(3)
    # morning-ish sun from the left/back so the near (camera) side shows form, shadow falls toward the lower right
    sun.rotation_euler = (-Vector((-0.55, 0.62, 0.62)).normalized()).to_track_quat('-Z', 'Y').to_euler()

def lines_and_paint(sc, coll, px_w, kuwa=None):
    sc.render.use_freestyle = True; sc.render.line_thickness_mode = 'ABSOLUTE'
    vl = sc.view_layers[0]; fs = vl.freestyle_settings; fs.crease_angle = math.radians(140)
    fs.as_render_pass = False
    ls = fs.linesets[0] if fs.linesets else fs.linesets.new("ink")
    if ls.linestyle is None: ls.linestyle = bpy.data.linestyles.new("ink")
    ls.linestyle.color = WARM_INK; ls.linestyle.alpha = 1.0; ls.linestyle.thickness = 1.0
    ls.select_by_visibility = True; ls.select_by_edge_types = True; ls.select_silhouette = ls.select_border = ls.select_crease = True
    ls.select_by_collection = True; ls.collection = coll; ls.collection_negation = 'EXCLUSIVE'
    sc.render.line_thickness = 0.55 + 0.55 * px_w / 1000
    sc.render.use_compositing = False
    st = sc.render.image_settings; st.media_type = 'MULTI_LAYER_IMAGE'; st.file_format = 'OPEN_EXR_MULTILAYER'; st.color_depth = '16'

def _srgb(x):
    import numpy as np
    x = np.clip(x, 0, 1); return np.where(x <= 0.0031308, 12.92 * x, 1.055 * np.power(x, 1 / 2.4) - 0.055)

def kuwahara(img, r):
    """classic 4-quadrant Kuwahara on an HxWx3 float image (box sums via integral images)."""
    import numpy as np
    H, W, _ = img.shape; lum = img @ np.array([0.299, 0.587, 0.114])
    pad = lambda a: np.pad(a, ((r, r), (r, r)) + ((0, 0),) * (a.ndim - 2), mode='edge')
    def integ(a):
        a = pad(a); s = np.zeros((a.shape[0] + 1, a.shape[1] + 1) + a.shape[2:]); s[1:, 1:] = a.cumsum(0).cumsum(1); return s
    I, I2, IC = integ(lum), integ(lum * lum), integ(img)
    n = (r + 1) ** 2; best = np.full((H, W), np.inf); out = np.zeros_like(img)
    ys, xs = np.arange(H) + r, np.arange(W) + r
    for dy in (-r, 0):
        for dx in (-r, 0):
            y0 = (ys + dy)[:, None]; x0 = (xs + dx)[None, :]; y1 = y0 + r + 1; x1 = x0 + r + 1
            box = lambda S: S[y1, x1] - S[y0, x1] - S[y1, x0] + S[y0, x0]
            m = box(I) / n; v = box(I2) / n - m * m
            c = np.stack([IC[..., k][y1, x1] - IC[..., k][y0, x1] - IC[..., k][y1, x0] + IC[..., k][y0, x0] for k in range(3)], -1) / n
            sel = v < best; best = np.where(sel, v, best); out[sel] = c[sel]
    return out

def post(exr, png, r=2, keep_alpha=False, lines_exr=None):
    """paint pass (Kuwahara on the shaded image) then the thin warm lines laid on top, untouched."""
    import numpy as np, OpenEXR
    from PIL import Image
    ch = OpenEXR.File(exr).channels()
    comb = next(v.pixels for k, v in ch.items() if k.endswith("Combined")).astype(np.float32)
    a = np.clip(comb[..., 3:4], 0, 1); rgb = _srgb(comb[..., :3] / np.maximum(a, 1e-4))
    if r > 0: rgb = kuwahara(rgb, r)
    lum = (rgb @ np.array([0.299, 0.587, 0.114]))[..., None]
    rgb = np.clip(lum + (rgb - lum) * 1.12, 0, 1); rgb = np.clip(0.5 + (rgb - 0.5) * 1.08, 0, 1)
    if lines_exr:
        lc = OpenEXR.File(lines_exr).channels()
        fsp = next(v.pixels for k, v in lc.items() if k.endswith("Combined")).astype(np.float32); fa = np.clip(fsp[..., 3:4], 0, 1)
        frgb = _srgb(fsp[..., :3] / np.maximum(fa, 1e-4))
        if keep_alpha:   # premultiply-free over for transparent sprites
            rgb = rgb * (1 - fa) * a / np.maximum(a + fa * (1 - a), 1e-4) + frgb * fa / np.maximum(a + fa * (1 - a), 1e-4)
            a = a + fa * (1 - a)
        else:
            rgb = rgb * (1 - fa) + frgb * fa
    else:
        pass
    if keep_alpha:
        out = np.concatenate([rgb, a], -1); Image.fromarray((np.clip(out, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA").save(png)
    else:
        Image.fromarray((np.clip(rgb, 0, 1) * 255 + 0.5).astype(np.uint8), "RGB").save(png)

def nozzle_glow(strength=6.0):
    for m in bpy.data.materials:
        if m.name.startswith("nozin") or m.name == "nozglow":
            p = m.node_tree.nodes.get("Principled BSDF")
            p.inputs["Emission Color"].default_value = (1.0, 0.55, 0.25, 1); p.inputs["Emission Strength"].default_value = strength

def apply(sc, sun, coll, px_w, kuwa=None):
    for m in list(bpy.data.materials): rebuild(m)
    lights(sc, sun); lines_and_paint(sc, coll, px_w, kuwa)
    sc.view_settings.view_transform = 'Standard'; sc.view_settings.look = 'None'
