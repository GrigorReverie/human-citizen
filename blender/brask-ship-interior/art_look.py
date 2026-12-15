# Brask art pass: paint zones + liveries + wear + damage marks (2026-12-11).
# Every painted part belongs to a zone material: main ("paint"), second ("olive"), under ("gun"), accent ("orange").
# A livery is only colours + wear amounts, so new paint jobs need no modelling. Damage marks are "fields"
# (centre, radius, kind) in model coordinates that every zone material reads.
import bpy, math

ZONES = {"paint": "main", "olive": "second", "gun": "under", "orange": "accent"}
ZONE_ID = {"main": (0.95, 0.85, 0.2), "second": (0.2, 0.6, 0.25), "under": (0.2, 0.35, 0.9), "accent": (0.95, 0.3, 0.1),
           "decal": (0.9, 0.2, 0.8), "glass": (0.3, 0.9, 0.95), "metal": (0.45, 0.45, 0.45)}

LIVERIES = {
    # factory fresh: crisp off-white over olive, gunmetal underside, orange tabs; barely any wear
    "factory": dict(main=(0.66, 0.645, 0.6), second=(0.31, 0.33, 0.23), under=(0.24, 0.25, 0.27), accent=(0.86, 0.38, 0.08),
                    decal=(0.12, 0.12, 0.12), decal2=(0.86, 0.38, 0.08),
                    wear=0.12, grime=0.25, rust=0.0, fade=0.0, swap=0.0),
    # used-up commercial trader: sun-faded ochre company colours over charcoal, swapped panels, stencils, grime, rust
    "trader": dict(main=(0.62, 0.45, 0.2), second=(0.16, 0.16, 0.155), under=(0.21, 0.21, 0.2), accent=(0.72, 0.68, 0.6),
                   decal=(0.14, 0.135, 0.13), decal2=(0.74, 0.70, 0.62),
                   wear=1.0, grime=1.0, rust=1.0, fade=0.55, swap=0.13),
}
PRIMER = (0.40, 0.45, 0.33)
SOOT = (0.03, 0.028, 0.026)
BURNT = (0.24, 0.14, 0.07)
BARE = (0.52, 0.52, 0.54)
SWAP_COLS = [(0.40, 0.45, 0.33), (0.62, 0.61, 0.57), (0.36, 0.37, 0.38)]   # primer, old factory white, grey

FIELDS = []   # dicts: kind (scorch|soot|bare|scrape|primer|heat), c, r | dir, L, w | half (box)

def _n(nt, t, **kw):
    n = nt.nodes.new(t)
    for k, v in kw.items(): setattr(n, k, v)
    return n

def _mr(nt, L, src, a, b, lo=0.0, hi=1.0, smooth=True):
    m = _n(nt, "ShaderNodeMapRange"); m.clamp = True
    if smooth: m.interpolation_type = 'SMOOTHSTEP'
    m.inputs["From Min"].default_value = a; m.inputs["From Max"].default_value = b
    m.inputs["To Min"].default_value = lo; m.inputs["To Max"].default_value = hi
    L.new(src, m.inputs["Value"]); return m.outputs[0]

def _math(nt, L, op, a, b=None, clamp=False):
    m = _n(nt, "ShaderNodeMath", operation=op); m.use_clamp = clamp
    for i, s in enumerate((a, b)):
        if s is None: continue
        if isinstance(s, (int, float)): m.inputs[i].default_value = s
        else: L.new(s, m.inputs[i])
    return m.outputs[0]

def _vm(nt, L, op, a, b=None):
    m = _n(nt, "ShaderNodeVectorMath", operation=op)
    for i, s in enumerate((a, b)):
        if s is None: continue
        if isinstance(s, (tuple, list)): m.inputs[i].default_value = s
        else: L.new(s, m.inputs[i])
    return m.outputs["Value"] if op in ("LENGTH", "DOT_PRODUCT", "DISTANCE") else m.outputs["Vector"]

def _mix(nt, L, fac, a, b, blend='MIX'):
    m = _n(nt, "ShaderNodeMix", data_type='RGBA', blend_type=blend); m.clamp_factor = True
    for i, s in ((0, fac), (6, a), (7, b)):
        if isinstance(s, (int, float)): m.inputs[i].default_value = s
        elif isinstance(s, (tuple, list)): m.inputs[i].default_value = (*s[:3], 1)
        else: L.new(s, m.inputs[i])
    return m.outputs[2]

def _mixf(nt, L, fac, a, b):
    m = _n(nt, "ShaderNodeMix", data_type='FLOAT'); m.clamp_factor = True
    for i, s in ((0, fac), (2, a), (3, b)):
        if isinstance(s, (int, float)): m.inputs[i].default_value = s
        else: L.new(s, m.inputs[i])
    return m.outputs[0]

def _field_mask(nt, L, pos, f):
    """0..1 mask of one field at the shading point (object coords = model coords)."""
    d = _vm(nt, L, 'SUBTRACT', pos, tuple(f["c"]))
    k = f["kind"]
    if k in ("soot", "scrape"):          # streak: starts at c, runs along dir for L, width w
        dv = tuple(f["dir"])
        al = _vm(nt, L, 'DOT_PRODUCT', d, dv)
        sc = _n(nt, "ShaderNodeVectorMath", operation='SCALE'); sc.inputs[0].default_value = dv; L.new(al, sc.inputs["Scale"])
        perp = _vm(nt, L, 'LENGTH', _vm(nt, L, 'SUBTRACT', d, sc.outputs["Vector"]))
        w = f["w"]; Ls = f["L"]
        m1 = _mr(nt, L, perp, w * 0.25, w, 1.0, 0.0)
        g1 = _mr(nt, L, al, -w * 0.6, 0.0, 0.0, 1.0)
        g2 = _mr(nt, L, al, Ls * 0.15, Ls, 1.0, 0.0)
        return _math(nt, L, 'MULTIPLY', _math(nt, L, 'MULTIPLY', m1, g1), g2)
    if k == "primer":                    # box footprint (half sizes)
        hx, hy, hz = f["half"]
        ab = _n(nt, "ShaderNodeVectorMath", operation='ABSOLUTE'); L.new(d, ab.inputs[0])
        sp = _n(nt, "ShaderNodeSeparateXYZ"); L.new(ab.outputs["Vector"], sp.inputs[0])
        a = _mr(nt, L, sp.outputs[0], hx - 0.03, hx, 1.0, 0.0, False)
        b = _mr(nt, L, sp.outputs[1], hy - 0.03, hy, 1.0, 0.0, False)
        c = _mr(nt, L, sp.outputs[2], hz - 0.03, hz, 1.0, 0.0, False)
        return _math(nt, L, 'MULTIPLY', _math(nt, L, 'MULTIPLY', a, b), c)
    dist = _vm(nt, L, 'LENGTH', d)
    return _mr(nt, L, dist, f["r"] * 0.15, f["r"], 1.0, 0.0)

def _sum(nt, L, socks):
    if not socks: return None
    s = socks[0]
    for t in socks[1:]: s = _math(nt, L, 'ADD', s, t, clamp=True)
    return s

def _panels(nt, L, tc, sxyz, snrm, cols=((1, 1, 1), (0.86, 0.86, 0.85)), mortar=(0.30, 0.27, 0.25), seam=0.028, off=0.0):
    """triplanar rectangular panels (2.9 x 1.45 m sides, 2.9 x 1.9 m tops), same layout as the locked paint look."""
    def brick(a, b, w, h, o):
        cx = _n(nt, "ShaderNodeCombineXYZ"); L.new(sxyz.outputs[a], cx.inputs[0]); L.new(sxyz.outputs[b], cx.inputs[1])
        cx.inputs[2].default_value = o
        add = _vm(nt, L, 'ADD', cx.outputs[0], (o, o * 0.7, 0))
        br = _n(nt, "ShaderNodeTexBrick", offset=0.5, squash=1.0)
        br.inputs["Scale"].default_value = 1.0; br.inputs["Mortar Size"].default_value = seam; br.inputs["Mortar Smooth"].default_value = 0.2
        br.inputs["Brick Width"].default_value = w; br.inputs["Row Height"].default_value = h; br.inputs["Bias"].default_value = 0.0
        br.inputs["Color1"].default_value = (*cols[0], 1); br.inputs["Color2"].default_value = (*cols[1], 1)
        br.inputs["Mortar"].default_value = (*mortar, 1)
        L.new(add, br.inputs["Vector"]); return br.outputs["Color"]
    side = brick(0, 2, 2.9, 1.45, 0.37 + off); top = brick(0, 1, 2.9, 1.9, 1.11 + off); end = brick(1, 2, 1.9, 1.45, 0.73 + off)
    def absstep(i):
        ab = _math(nt, L, 'ABSOLUTE', snrm.outputs[i]); return _math(nt, L, 'GREATER_THAN', ab, 0.62)
    m1 = _mix(nt, L, absstep(0), side, end)
    return _mix(nt, L, absstep(2), m1, top)

def zone_mat(m, base, liv, panels=True, decal=False):
    """rebuild a zone material: livery colour, panels, swapped panels, sun fade, mottling, grime, chips, rust,
    damage fields, crevice dirt; back faces (inside of torn skin) show primer."""
    m.use_nodes = True; m["painted"] = 1; m["zone"] = 1
    nt = m.node_tree; L = nt.links
    for n in list(nt.nodes):
        if n.type not in ('OUTPUT_MATERIAL',): nt.nodes.remove(n)
    out = nt.nodes.get("Material Output")
    p = _n(nt, "ShaderNodeBsdfPrincipled"); L.new(p.outputs[0], out.inputs[0])
    tc = _n(nt, "ShaderNodeTexCoord"); pos = tc.outputs["Object"]
    sx = _n(nt, "ShaderNodeSeparateXYZ"); L.new(pos, sx.inputs[0])
    geo = _n(nt, "ShaderNodeNewGeometry"); sn = _n(nt, "ShaderNodeSeparateXYZ"); L.new(geo.outputs["Normal"], sn.inputs[0])
    wear, grime, rust, fade, swap = liv["wear"], liv["grime"], liv["rust"], liv["fade"], liv["swap"]
    col = None
    # base + swapped replacement panels (per-panel random value from a second brick set)
    if panels and swap > 0 and not decal:
        rnd = _panels(nt, L, tc, sx, sn, cols=((0, 0, 0), (1, 1, 1)), mortar=(0, 0, 0))
        rs = _n(nt, "ShaderNodeSeparateColor"); L.new(rnd, rs.inputs[0])
        pick = _mr(nt, L, rs.outputs[0], 1 - swap - 0.002, 1 - swap, 0.0, 1.0, False)
        rnd2 = _panels(nt, L, tc, sx, sn, cols=((0, 0, 0), (1, 1, 1)), mortar=(0, 0, 0), off=2.3)
        r2 = _n(nt, "ShaderNodeSeparateColor"); L.new(rnd2, r2.inputs[0])
        cr = _n(nt, "ShaderNodeValToRGB"); L.new(r2.outputs[0], cr.inputs[0]); cr.color_ramp.interpolation = 'CONSTANT'
        e = cr.color_ramp.elements; e[0].color = (*SWAP_COLS[0], 1); e[1].position = 0.45; e[1].color = (*SWAP_COLS[1], 1)
        e3 = cr.color_ramp.elements.new(0.8); e3.color = (*SWAP_COLS[2], 1)
        col = _mix(nt, L, pick, tuple(base), cr.outputs[0])
    else:
        col = _mix(nt, L, 0.0, tuple(base), tuple(base))
    # sun fade on up-facing surfaces (trader)
    if fade > 0:
        up = _mr(nt, L, sn.outputs[2], 0.1, 0.9, 0.0, fade)
        faded = _mix(nt, L, 0.45, col, (0.80, 0.78, 0.72))
        col = _mix(nt, L, up, col, faded)
    # mottling
    nz = _n(nt, "ShaderNodeTexNoise"); nz.inputs["Scale"].default_value = 0.35; nz.inputs["Detail"].default_value = 4
    L.new(pos, nz.inputs["Vector"])
    mot = _mr(nt, L, nz.outputs["Fac"], 0.3, 0.7, 0.86 - 0.04 * wear, 1.07, False)
    col = _mix(nt, L, 1.0, col, _n_rgb(nt, L, mot), 'MULTIPLY')
    if panels and not decal:
        pan = _panels(nt, L, tc, sx, sn)
        col = _mix(nt, L, 1.0, col, pan, 'MULTIPLY')
    # grime streaks (run down)
    mp = _n(nt, "ShaderNodeMapping"); mp.inputs["Scale"].default_value = (1.6, 1.6, 0.12); L.new(pos, mp.inputs["Vector"])
    gs = _n(nt, "ShaderNodeTexNoise"); gs.inputs["Scale"].default_value = 2.2; gs.inputs["Detail"].default_value = 6; L.new(mp.outputs[0], gs.inputs["Vector"])
    gf = _mr(nt, L, gs.outputs["Fac"], 0.5, 0.75, 0.0, 0.12 + 0.3 * grime)
    col = _mix(nt, L, gf, col, (0.55, 0.47, 0.38), 'MULTIPLY')
    # underside road dust (trader: heavier)
    dn = _mr(nt, L, sn.outputs[2], -0.2, -0.9, 0.0, 0.1 + 0.25 * grime)
    col = _mix(nt, L, dn, col, (0.55, 0.45, 0.35))
    # edge wear from a bevel-normal difference + noise chips
    bev = _n(nt, "ShaderNodeBevel", samples=4); bev.inputs["Radius"].default_value = 0.06
    edge = _math(nt, L, 'SUBTRACT', 1.0, _vm(nt, L, 'DOT_PRODUCT', bev.outputs[0], geo.outputs["Normal"]))
    cn = _n(nt, "ShaderNodeTexNoise"); cn.inputs["Scale"].default_value = 7.0; cn.inputs["Detail"].default_value = 8
    cn.inputs["Roughness"].default_value = 0.65; L.new(pos, cn.inputs["Vector"])
    chip_n = _mr(nt, L, cn.outputs["Fac"], 0.71 - 0.025 * wear, 0.73 - 0.025 * wear, 0.0, 1.0, False)
    chip_e = _mr(nt, L, _math(nt, L, 'MULTIPLY', edge, _math(nt, L, 'ADD', 0.4, cn.outputs["Fac"])), 0.06 - 0.03 * wear, 0.09 - 0.03 * wear, 0.0, 1.0, False)
    col = _mix(nt, L, _math(nt, L, 'MULTIPLY', chip_n, 0.25 + 0.6 * wear), col, (0.34, 0.35, 0.31))
    bare = [_math(nt, L, 'MULTIPLY', chip_e, 0.3 + 0.7 * wear)]
    if rust > 0:
        rm = _n(nt, "ShaderNodeMapping"); rm.inputs["Scale"].default_value = (5.0, 5.0, 0.25); rm.inputs["Location"].default_value = (3.1, 7.7, 1.3)
        L.new(pos, rm.inputs["Vector"])
        rn = _n(nt, "ShaderNodeTexNoise"); rn.inputs["Scale"].default_value = 1.4; rn.inputs["Detail"].default_value = 3; L.new(rm.outputs[0], rn.inputs["Vector"])
        rr = _mr(nt, L, rn.outputs["Fac"], 0.64, 0.8, 0.0, 0.55 * rust)
        col = _mix(nt, L, rr, col, (0.50, 0.28, 0.14))
    # damage fields
    soot, burn, heat, prim = [], [], [], []
    for f in FIELDS:
        mk = _field_mask(nt, L, pos, f); k = f["kind"]
        if k == "scorch":
            burn.append(_mr(nt, L, mk, 0.05, 0.45)); soot.append(_mr(nt, L, mk, 0.35, 0.75))
            bare.append(_math(nt, L, 'MULTIPLY', _mr(nt, L, mk, 0.55, 0.8), _mr(nt, L, cn.outputs["Fac"], 0.45, 0.55)))
        elif k == "graze":   # glancing hit on armour: paint burnt + scoured to metal, little soot
            burn.append(_math(nt, L, 'MULTIPLY', _mr(nt, L, mk, 0.05, 0.4), 0.7))
            bare.append(_math(nt, L, 'MULTIPLY', _mr(nt, L, mk, 0.45, 0.75), _mr(nt, L, cn.outputs["Fac"], 0.35, 0.5)))
            soot.append(_math(nt, L, 'MULTIPLY', _mr(nt, L, mk, 0.5, 0.9), 0.35))
        elif k == "soot": soot.append(_math(nt, L, 'MULTIPLY', mk, f.get("a", 0.85)))
        elif k == "bare": bare.append(_math(nt, L, 'MULTIPLY', _mr(nt, L, mk, 0.2, 0.5), _mr(nt, L, cn.outputs["Fac"], 0.35, 0.5)))
        elif k == "heat": heat.append(mk)
        elif k == "primer": prim.append(mk)
        elif k == "scrape":
            sm = _n(nt, "ShaderNodeMapping"); sm.inputs["Scale"].default_value = (0.08, 22.0, 22.0); L.new(pos, sm.inputs["Vector"])
            sc = _n(nt, "ShaderNodeTexNoise"); sc.inputs["Scale"].default_value = 1.0; sc.inputs["Detail"].default_value = 3; L.new(sm.outputs[0], sc.inputs["Vector"])
            lines_ = _mr(nt, L, sc.outputs["Fac"], 0.55, 0.62, 0.0, 1.0, False)
            bare.append(_math(nt, L, 'MULTIPLY', _mr(nt, L, mk, 0.1, 0.6), lines_))
            soot.append(_math(nt, L, 'MULTIPLY', mk, 0.25))
    S = lambda lst: _sum(nt, L, lst)
    if prim: col = _mix(nt, L, S(prim), col, PRIMER)
    bare_s = S(bare)
    col = _mix(nt, L, bare_s, col, BARE)
    if heat: col = _mix(nt, L, S(heat), col, (0.30, 0.27, 0.36))
    if burn:
        bn = _n(nt, "ShaderNodeTexNoise"); bn.inputs["Scale"].default_value = 6.0; bn.inputs["Detail"].default_value = 6; L.new(pos, bn.inputs["Vector"])
        bsum = _math(nt, L, 'MULTIPLY', S(burn), _mr(nt, L, bn.outputs["Fac"], 0.3, 0.6, 0.6, 1.0, False))
        col = _mix(nt, L, bsum, col, BURNT)
    soot_s = S(soot)
    if soot_s is not None: col = _mix(nt, L, soot_s, col, SOOT)
    # crevice dirt
    ao = _n(nt, "ShaderNodeAmbientOcclusion", samples=4, only_local=True); ao.inputs["Distance"].default_value = 0.6
    dk = _mr(nt, L, ao.outputs["AO"], 0.35, 1.0, 0.45 + 0.1 * grime, 0.0, False)
    col = _mix(nt, L, dk, col, (0.16, 0.12, 0.09))
    # back faces = primer (inside of torn skin, curled flaps)
    col = _mix(nt, L, geo.outputs["Backfacing"], col, PRIMER)
    L.new(col, p.inputs["Base Color"])
    rough = _mixf(nt, L, bare_s, 0.62, 0.38)
    if soot_s is not None: rough = _mixf(nt, L, soot_s, rough, 0.95)
    L.new(rough, p.inputs["Roughness"])
    L.new(_math(nt, L, 'MULTIPLY', bare_s, 0.7), p.inputs["Metallic"])
    aov(nt, L, "zone", liv.get("_zone", (0.5, 0.5, 0.5)))

def _n_rgb(nt, L, val):
    c = _n(nt, "ShaderNodeCombineColor"); [L.new(val, c.inputs[i]) for i in range(3)]; return c.outputs[0]

def aov(nt, L, name, col):
    o = _n(nt, "ShaderNodeOutputAOV"); o.aov_name = name; o.inputs["Color"].default_value = (*col, 1)

def simple(name, col, rough=0.5, metal=0.0, emit=None, es=0.0):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name); m.use_nodes = True
    p = m.node_tree.nodes.get("Principled BSDF")
    p.inputs["Base Color"].default_value = (*col, 1); p.inputs["Roughness"].default_value = rough; p.inputs["Metallic"].default_value = metal
    if emit: p.inputs["Emission Color"].default_value = (*emit, 1); p.inputs["Emission Strength"].default_value = es
    m.diffuse_color = (*col, 1); return m

def glass_mat(cracks=()):
    """tinted cockpit glass you can see into; shadow rays pass (so the cockpit is lit), optional crack stars."""
    m = bpy.data.materials.get("window") or bpy.data.materials.new("window"); m.use_nodes = True; m["painted"] = 1
    nt = m.node_tree; L = nt.links
    for n in list(nt.nodes):
        if n.type != 'OUTPUT_MATERIAL': nt.nodes.remove(n)
    out = nt.nodes.get("Material Output")
    g = _n(nt, "ShaderNodeBsdfPrincipled")
    g.inputs["Base Color"].default_value = (0.62, 0.74, 0.76, 1); g.inputs["Roughness"].default_value = 0.04
    g.inputs["Transmission Weight"].default_value = 1.0; g.inputs["IOR"].default_value = 1.12
    tr = _n(nt, "ShaderNodeBsdfTransparent"); tr.inputs[0].default_value = (0.62, 0.74, 0.76, 1)
    lp = _n(nt, "ShaderNodeLightPath")
    mx = _n(nt, "ShaderNodeMixShader"); L.new(lp.outputs["Is Shadow Ray"], mx.inputs[0]); L.new(g.outputs[0], mx.inputs[1]); L.new(tr.outputs[0], mx.inputs[2])
    sh = mx.outputs[0]
    if cracks:
        tc = _n(nt, "ShaderNodeTexCoord"); pos = tc.outputs["Object"]
        vo = _n(nt, "ShaderNodeTexVoronoi", feature='DISTANCE_TO_EDGE'); vo.inputs["Scale"].default_value = 9.0
        L.new(pos, vo.inputs["Vector"])
        lines_ = _mr(nt, L, vo.outputs["Distance"], 0.0, 0.035, 1.0, 0.0, False)
        ms = []
        for c, r in cracks:
            d = _vm(nt, L, 'LENGTH', _vm(nt, L, 'SUBTRACT', pos, tuple(c)))
            ms.append(_mr(nt, L, d, r * 0.2, r, 1.0, 0.0))
        k = _math(nt, L, 'MULTIPLY', _sum(nt, L, ms), lines_)
        wh = _n(nt, "ShaderNodeBsdfDiffuse"); wh.inputs[0].default_value = (0.85, 0.88, 0.88, 1)
        m2 = _n(nt, "ShaderNodeMixShader"); L.new(k, m2.inputs[0]); L.new(sh, m2.inputs[1]); L.new(wh.outputs[0], m2.inputs[2]); sh = m2.outputs[0]
    L.new(sh, out.inputs[0])
    aov(nt, L, "zone", ZONE_ID["glass"])
    return m

def apply_livery(livname):
    liv = dict(LIVERIES[livname])
    for mname, zone in ZONES.items():
        m = bpy.data.materials.get(mname)
        if m is None: continue
        liv["_zone"] = ZONE_ID[zone]
        zone_mat(m, liv[zone], liv)
    for m in bpy.data.materials:
        if m.name.startswith("decal_"):
            liv["_zone"] = ZONE_ID["decal"]
            zone_mat(m, liv["decal2" if m.name.endswith("2") else "decal"], liv, panels=False, decal=True)
        if m.name.startswith("patch_"):
            liv["_zone"] = ZONE_ID["main"]
            zone_mat(m, (0.42, 0.43, 0.40) if m.name.endswith("a") else SWAP_COLS[0], liv, panels=False)
