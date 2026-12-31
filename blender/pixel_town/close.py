"""The close view of the town kit (Grigor 12-31: "when you zoom in, you see more details"): any piece that town.py and its
sister files draw at 6 cm a texel, drawn again at 2 cm with what is too small for the coarse picture: rivets, panel lines,
door handles, window bars, paint chips, wood grain, cloth folds, worn edges. The big shapes and the overall colours stay
those of the coarse picture (pack_fine.py sees to it), so the two can be mixed by zoom without anything jumping.

  SHIP_AO=7 python3 close.py <cells dir> town_office,town_cantina_cut,...
Writes <piece>.npz: col (RGBA, 2 cm a texel), anchor, mpp. blender/zoom/pack_fine.py lays them out for the game.
"""
import importlib
import json  # noqa: F401
import math
import os
import random
import sys
import time

import bpy
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import town as T  # noqa: E402

C = T.C
MODS = ["canyon", "caveprops", "creek", "creek2", "farm", "flora", "forest", "forest2", "ground", "infra", "life", "market", "nature", "padkit",
        "padkit2", "pens", "relics", "rocks2", "ruins", "saltflat", "security", "street", "trailkit", "vehicles", "wildsigns", "woods", "wreck", "wreck2", "yards"]
MPP = 0.02


# ------------------------------------------------------------------ what a surface shows from close by
WOODY = ("wood", "timber", "slat", "plank", "deck", "post", "pallet", "crate", "bench", "board", "log", "spool", "table", "shelf", "stall", "trunk", "bark")
CLOTHY = ("tarp", "awning", "cloth", "sack", "canvas", "rug", "net", "blanket", "linen", "shade", "sail", "bed")
STONY = ("plinth", "step", "slab", "conc", "stone", "rock", "gravel", "kerb", "basin", "floor", "salt", "mud", "clay", "dirt", "soil", "sand")
GLASSY = ("glass", "screen", "panel")
PLAIN = ("glow", "led", "lamp", "water", "leaf", "plant", "succ", "goods", "food", "green", "hair", "skin", "stain", "bay_dark", "hole")


def kind_of(name):
    n = name.lower()
    for k, keys in (("plain", PLAIN), ("glass", GLASSY), ("cloth", CLOTHY), ("stone", STONY), ("wood", WOODY)):
        if any(q in n for q in keys):
            return k
    return "metal"


FLOOR = [None]             # while an indoor floor is laid: "wood" or "metal"


def surface(nt, geo, sep, out, name):
    N, L = nt.nodes.new, nt.links.new
    kind = kind_of(name)
    if kind == "plain":
        return out

    def noise(scale, stretch=(1, 1, 1), detail=2.0, seed=0.0):
        mp = N("ShaderNodeMapping")
        mp.inputs["Scale"].default_value = stretch
        mp.inputs["Location"].default_value = (seed * 3.7, seed * 9.1, seed * 5.3)
        L(geo.outputs["Position"], mp.inputs["Vector"])
        n = N("ShaderNodeTexNoise")
        n.inputs["Scale"].default_value = scale
        n.inputs["Detail"].default_value = detail
        L(mp.outputs[0], n.inputs["Vector"])
        return n.outputs[0]

    def ramp(v, lo, hi, a=0.0, b=1.0):
        r = N("ShaderNodeMapRange")
        for k, x in (("From Min", lo), ("From Max", hi), ("To Min", a), ("To Max", b)):
            r.inputs[k].default_value = x
        L(v, r.inputs["Value"])
        return r.outputs[0]

    def mul(a, b):
        m = N("ShaderNodeMath")
        m.operation = "MULTIPLY"
        L(a, m.inputs[0])
        if isinstance(b, (int, float)):
            m.inputs[1].default_value = b
        else:
            L(b, m.inputs[1])
        return m.outputs[0]

    def tone(col, v):                 # colour times a number round 1
        m = N("ShaderNodeVectorMath")
        m.operation = "SCALE"
        L(col, m.inputs[0])
        L(v, m.inputs["Scale"])
        return m.outputs[0]

    def mix(col, rgb, f):
        m = N("ShaderNodeMix")
        m.data_type = "RGBA"
        L(f, m.inputs["Factor"])
        L(col, m.inputs["A"])
        m.inputs["B"].default_value = list(C.srgb_to_lin(rgb)) + [1.0]
        return m.outputs["Result"]
    if FLOOR[0]:
        br = N("ShaderNodeTexBrick")
        wood = FLOOR[0] == "wood"
        for k, v in (("Scale", 1.0), ("Mortar Size", .007 if wood else .010), ("Mortar Smooth", 0.0), ("Brick Width", 2.6 if wood else 1.5), ("Row Height", .19 if wood else 1.0)):
            br.inputs[k].default_value = v
        br.offset = .37 if wood else 0.0
        for k, v in (("Color1", .84), ("Color2", 1.16), ("Mortar", .45)):
            br.inputs[k].default_value = (v, v, v, 1)
        L(geo.outputs["Position"], br.inputs["Vector"])
        out = tone(out, ramp(br.outputs["Color"], 0, 1.2, 0, 1.2) if wood else ramp(br.outputs["Color"], .4, 1.2, .62, 1.06))
        out = tone(out, ramp(noise(24, (.12, 1, 1), 3), .3, .7, .88, 1.12) if wood else ramp(noise(12, detail=3.0), .3, .7, .94, 1.06))
        return tone(out, ramp(noise(1.1, detail=4.0, seed=3), .35, .7, 1.06, .86))                 # trodden and darker in places
    side = ramp(sep.outputs["Z"], 0.7, 0.3)          # 1 on walls
    z = N("ShaderNodeSeparateXYZ")
    L(geo.outputs["Position"], z.inputs[0])
    low = ramp(z.outputs["Z"], 0.9, 0.1)
    if kind == "metal":
        out = tone(out, ramp(noise(8, (1, 1, .06), 2), .3, .7, .95, 1.05))              # faint runs down the sheet
        out = tone(out, ramp(noise(2.2, detail=3.0, seed=2), .3, .7, .92, 1.08))          # sheets that weathered unalike
        out = tone(out, ramp(noise(45, detail=0.0, seed=2), .3, .7, .97, 1.03))
        where = ramp(noise(.9, detail=1.0, seed=11), .50, .66)                            # wear comes in places, not everywhere alike
        where = mul(where, ramp(sep.outputs["Z"], .5, .9, 1.0, .22))                      # (a dark roof full of chips reads as litter)
        chip = ramp(noise(4.0, detail=5.0, seed=4), .60, .62)
        out = mix(out, (.46, .32, .23), mul(mul(chip, where), .72))                      # paint gone, rust under it
        out = mix(out, (.80, .70, .56), mul(mul(ramp(noise(5.0, detail=5.0, seed=8), .62, .64), mul(where, ramp(noise(1.1, detail=1.0, seed=17), .5, .6))), .45))      # rubbed bright
        out = mix(out, (.40, .27, .19), mul(mul(mul(ramp(noise(9, (1, 1, .05), 2, 5), .60, .74), side), ramp(noise(.8, detail=1.0, seed=21), .46, .64)), .55))    # thin rust runs
        out = mix(out, (.70, .52, .36), mul(mul(low, ramp(noise(7, detail=4.0, seed=6), .40, .66)), .45))     # dust thrown up
    elif kind == "wood":
        up = ramp(sep.outputs["Z"], .3, .7)
        g1, g2 = noise(26, (.10, 1, 1), 3), noise(26, (1, 1, .08), 3)
        m = N("ShaderNodeMix")
        m.data_type = "FLOAT"
        L(up, m.inputs[0])
        L(g2, m.inputs[2])
        L(g1, m.inputs[3])
        out = tone(out, ramp(m.outputs[0], .3, .7, .72, 1.26))
        out = tone(out, ramp(noise(5, seed=3), .3, .7, .9, 1.1))
        out = mix(out, (.22, .15, .10), mul(ramp(noise(13, detail=1.0, seed=7), .72, .75), .6))       # knots and nail holes
    elif kind == "cloth":
        out = tone(out, ramp(noise(2.6, (1, .35, 1), 3), .3, .7, .88, 1.12))                         # soft folds
        out = tone(out, ramp(noise(70, detail=0.0), .3, .7, .94, 1.06))                              # the weave
        w = N("ShaderNodeTexWave")                                                                   # widths sewn together
        w.wave_profile = "SAW"
        w.inputs["Scale"].default_value = .32
        L(geo.outputs["Position"], w.inputs["Vector"])
        out = tone(out, ramp(w.outputs[1], .97, .985, 1.0, .74))
        out = mix(out, (.86, .74, .56), mul(ramp(noise(1.6, detail=3.0, seed=5), .45, .80), 0.0 if "rug" in name else .10))    # bleached and dusty
    elif kind == "stone":
        out = tone(out, ramp(noise(26, detail=3.0), .28, .72, .89, 1.11))
        v = N("ShaderNodeTexVoronoi")
        v.feature = "DISTANCE_TO_EDGE"
        v.inputs["Scale"].default_value = 1.1
        L(geo.outputs["Position"], v.inputs["Vector"])
        crack = mul(ramp(v.outputs["Distance"], .012, .004), ramp(noise(1.3, seed=9), .52, .56))
        out = mix(out, (.18, .15, .13), mul(crack, .6))
        out = mix(out, (.74, .60, .44), mul(ramp(noise(2.4, detail=4.0, seed=2), .48, .66), .30))
    elif kind == "glass":
        w = N("ShaderNodeTexWave")
        w.bands_direction = "DIAGONAL"
        w.inputs["Scale"].default_value = .55
        w.inputs["Distortion"].default_value = .6
        L(geo.outputs["Position"], w.inputs["Vector"])
        out = mix(out, (.58, .68, .70), mul(ramp(w.outputs[1], .70, .86), .22))                      # the sky across the pane
        out = mix(out, (.66, .52, .38), mul(ramp(noise(12, detail=4.0, seed=1), .50, .72), .24))
    return out


# ------------------------------------------------------------------ small parts on doors, windows, walls and roofs
def many(b, boxes, m):
    """a lot of small boxes as one mesh: [centre, size]"""
    vs, fs = [], []
    for (x, y, z), (sx, sy, sz) in boxes:
        k = len(vs)
        for i in range(8):
            vs.append((x + sx * (.5 if i & 1 else -.5), y + sy * (.5 if i & 2 else -.5), z + sz * (.5 if i & 4 else -.5)))
        fs += [tuple(k + j for j in q) for q in ((0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4), (2, 6, 7, 3), (0, 4, 6, 2), (1, 3, 7, 5))]
    if not vs:
        return None
    me = bpy.data.meshes.new("many")
    me.from_pydata(vs, [], fs)
    ob = bpy.data.objects.new("many", me)
    bpy.context.collection.objects.link(ob)
    ob.data.materials.append(m)
    C.attach(ob, b.root)
    return ob


class Face:
    """a wall seen by the camera: u along it, out towards us, z up"""
    def __init__(self, x, y, face):
        self.x, self.y, self.s = x, y, face == "S"

    def __call__(self, u, out, z, su, so, sz):
        if self.s:
            return ((self.x + u, self.y - out, z), (su, so, sz))
        return ((self.x - out, self.y + u, z), (so, su, sz))


OLD = {k: getattr(T, k) for k in ("prefab", "door", "window", "roof_unit", "vent", "floor")}
DARK, EDGE = (.13, .13, .14), (.70, .70, .68)


def door(b, x, y, face="S", w=1.1, lamp=True, col=T.GRAPHITE):
    r = OLD["door"](b, x, y, face, w, lamp, col)
    f = Face(x, y, face)
    d, e = b.m("c_metal_dark", DARK), b.m("c_metal_edge", EDGE)
    li = b.m("c_metal_leaf%s" % str(col), tuple(min(1, v * 1.35 + .04) for v in col))
    lines, hi = [], []
    for z0, z1 in ((.22, .92), (1.06, 1.42)):                                  # pressed panels
        for u in (-w * .5 + .15, w * .5 - .15):
            lines.append(f(u, .115, (z0 + z1) / 2, .018, .012, z1 - z0))
        lines.append(f(0, .115, z0, w - .3, .012, .018))
        hi.append(f(0, .115, z1, w - .3, .012, .018))
    many(b, lines, d)
    many(b, hi, li)
    many(b, [f(0, .118, 1.72, w - .5, .014, .30)], b.m("c_glass", (.22, .30, .34)))
    many(b, [f(0, .122, 1.88, w - .46, .014, .02), f(0, .122, 1.56, w - .46, .014, .02), f(-(w - .5) / 2, .122, 1.72, .02, .014, .32), f((w - .5) / 2, .122, 1.72, .02, .014, .32)], e)
    many(b, [f(w * .5 - .11, .15, 1.05, .035, .05, .20), f(w * .5 - .11, .13, 1.22, .06, .03, .06)], e)       # handle and lock
    many(b, [f(-w * .5 - .01, .10, z, .05, .05, .13) for z in (.35, 1.1, 1.9)], e)                            # hinges
    many(b, [f(u, .078, z, .03, .02, .03) for z in np.arange(.15, 2.3, .36) for u in (-w * .5 - .07, w * .5 + .07)], d)
    many(b, [f(k * .09, .45 + .40, .165, .035, .02, .012) for k in range(int(-w * 5), int(w * 5) + 1)], d)     # treads
    many(b, [f(w * .5 + .27, .02, 1.3, .13, .05, .19)], d)
    many(b, [f(w * .5 + .27, .05, 1.33, .07, .02, .05)], b.m("c_led", (.42, .80, .62)))
    return r


def window(b, x, y, z, w=1.4, h=1.0, face="S", lit=True):
    r = OLD["window"](b, x, y, z, w, h, face, lit)
    f = Face(x, y, face)
    d, e = b.m("c_metal_dark", DARK), b.m("c_metal_edge", (.42, .43, .43))
    n = max(2, int(round(w / .7)))
    many(b, [f(-w / 2 + w * i / n, .10, z, .035, .03, h) for i in range(1, n)] + [f(0, .10, z + h * .18, w, .03, .03)], d)
    many(b, [f(0, .065, z + h / 2 + .075, w + .16, .02, .015), f(-w / 2 - .075, .065, z, .015, .02, h + .16)], e)
    rng = random.Random(int(x * 37 + y * 11 + z * 5))
    drop = rng.choice((.16, .30, .44)) * h                                     # a blind let down by hand, never two alike
    many(b, [f(0, .092, z + h / 2 - .03 - k * .055, w - .04, .008, .03) for k in range(int(drop / .055))], b.m("c_clothblind", (.56, .50, .40)))
    many(b, [f(u, .20, z - h / 2 - .06, .025, .02, .025) for u in np.linspace(-w / 2, w / 2, 4)], e)
    return r


def prefab(b, cx, cy, w, d, h, wall, seed, roof=T.GRAPHITE, seams=1.2, plinth=True):
    top = OLD["prefab"](b, cx, cy, w, d, h, wall, seed, roof, seams, plinth)
    rng = random.Random(seed * 7 + 1)
    line = b.m("c_metal_line%s" % str(wall), tuple(v * .62 for v in wall))
    lip = b.m("c_metal_lip%s" % str(wall), tuple(min(1, v * 1.16 + .03) for v in wall))
    riv = b.m("c_metal_rivet%s" % str(wall), tuple(v * .52 for v in wall))
    for face, x, y, ln in (("S", cx, cy - d / 2, w), ("W", cx - w / 2, cy, d)):
        f = Face(x, y, face)
        n = max(1, int(ln / seams))
        dark, light, dots = [], [], []
        for i in range(0, n + 1):
            u = -ln / 2 + i * ln / n
            if 0 < i < n:
                dark.append(f(u - .035, .042, h / 2, .014, .01, h - .12))
                light.append(f(u + .036, .042, h / 2, .012, .01, h - .12))
            for z in np.arange(.42, h - .1, .34):
                for s in (-.085, .085):
                    if abs(u + s) < ln / 2 - .02:
                        dots.append(f(u + s, .012, z, .026, .02, .026))
            if i < n:                                                        # each sheet is made of two, joined at its own height
                z = rng.choice((h * .36, h * .5, h * .64))
                dark.append(f(u + ln / n / 2, .006, z, ln / n - .1, .012, .016))
                light.append(f(u + ln / n / 2, .006, z - .018, ln / n - .1, .012, .012))
        many(b, dark, line)
        many(b, light, lip)
        many(b, dots, riv)
        # what runs along a wall: a pipe with its clips, a box with a label, a grille
        if ln > 4:
            u = ln / 2 - .28
            many(b, [f(u, .05, h / 2 + .1, .05, .05, h - .3)] + [f(u, .06, z, .10, .05, .03) for z in np.arange(.5, h, .7)], b.m("c_metal_pipe", (.40, .40, .39)))
            many(b, [f(u - .02, .08, 1.35, .26, .12, .34)], b.m("c_metal_box", (.46, .47, .45)))
            many(b, [f(u - .02, .145, 1.42, .12, .01, .07)], b.m("c_metal_label", (.82, .62, .22)))
            u = -ln / 2 + .75
            many(b, [f(u, .012, .62, .52, .02, .30)], b.m("c_metal_dark", DARK))
            many(b, [f(u, .03, .50 + k * .05, .50, .02, .022) for k in range(6)], b.m("c_metal_slat", (.50, .50, .47)))
        # the roof's edge: a lighter fold, screws, a joint now and then
        many(b, [f(0, .152, h + .225, ln + .3, .01, .02)], b.m("c_metal_roofedge", tuple(min(1, v * 1.7) for v in roof)))
        many(b, [f(q, .153, h + .11, .024, .012, .024) for q in np.arange(-ln / 2, ln / 2, .3)] + [f(q, .152, h + .12, .014, .01, .23) for q in np.arange(-ln / 2 + 1.1, ln / 2, 2.2)], b.m("c_metal_roofdark", tuple(v * .5 for v in roof)))
    many(b, [((cx + u, cy + v, h + .372), (.03, .03, .01)) for v in np.arange(-d / 2 + .75, d / 2 - .1, 1.5) for u in np.arange(-w / 2 + .2, w / 2, .4)], b.m("c_metal_roofdark", tuple(v * .5 for v in roof)))
    return top


def floor(b, spec, rgb, planks=0.0):
    FLOOR[0] = "wood" if rgb[0] > rgb[2] * 1.25 else "metal"
    OLD["floor"](b, spec, rgb, planks)
    FLOOR[0] = None


def roof_unit(b, x, y, z, s=1.0):
    OLD["roof_unit"](b, x, y, z, s)
    d = b.m("c_metal_dark", DARK)
    many(b, [((x, y - .555 * s, z + (.14 + k * .09) * s), (1.36 * s, .02, .035)) for k in range(7)] + [((x - .805 * s, y, z + (.14 + k * .09) * s), (.02, .86 * s, .035)) for k in range(7)], d)
    many(b, [((x + .3 * s, y, z + .84 * s), (.74 * s, .03, .02)), ((x + .3 * s, y, z + .84 * s), (.03, .74 * s, .02))], b.m("c_metal_edge", EDGE))


def vent(b, x, y, z):
    OLD["vent"](b, x, y, z)
    for k in (.12, .5):
        b.cyl((x, y, z + k), .135, .03, b.m("c_metal_dark", DARK), segs=10)


for _k, _f in (("prefab", prefab), ("door", door), ("window", window), ("roof_unit", roof_unit), ("vent", vent), ("floor", floor)):
    setattr(T, _k, _f)
for _m in MODS:                         # after the parts above are in place; files that took a part by name get the new one too
    _mod = importlib.import_module(_m)
    for _k in OLD:
        if getattr(_mod, _k, None) is OLD[_k]:
            setattr(_mod, _k, getattr(T, _k))


# ------------------------------------------------------------------ the picture
def edges(a, nv, hh):
    """+1 on an outer edge that catches the light, -1 in a corner (from the normals; only where the surface runs on)"""
    nx, ny = nv[..., 0], nv[..., 1]

    def d(q, ax):
        return np.roll(q, -1, ax) - np.roll(q, 1, ax)
    cv = d(nx, 1) - d(ny, 0)
    hm = hh * T.RANGE
    run = (np.abs(d(hm, 0)) < .16) & (np.abs(d(hm, 1)) < .16) & (np.minimum(np.roll(a, 2, 0), np.minimum(np.roll(a, -2, 0), np.minimum(np.roll(a, 2, 1), np.roll(a, -2, 1)))) > .5)
    return np.clip(cv, -1, 1) * run


OUT = [""]


def keep(name, a, col, nv, hh, aor, cw, ch, anchor_px):
    ao = np.clip(aor[..., 0] / np.maximum(a, 1e-6), 0, 1)
    e = edges(a, nv, hh)
    rng = np.random.default_rng(5)
    rub = rng.random((a.shape[0] // 12 + 2, a.shape[1] // 12 + 2)).repeat(12, 0).repeat(12, 1)[:a.shape[0], :a.shape[1]]
    k = 1.0 + np.where(e > 0, e * (.25 + .5 * rub), e * .45)
    col = col * (0.45 + 0.55 * ao)[..., None] * k[..., None]
    ss = T.SS
    ac = a.reshape(ch, ss, cw, ss).mean(axis=(1, 3))
    cc = C.lin_to_srgb(C.box(col, a))
    on = ac >= .45
    im = np.zeros((ch, cw, 4), np.uint8)
    im[..., :3] = np.clip(cc * 255 + .5, 0, 255)
    im[..., 3] = np.where(on, 255, 0)
    ys, xs = np.nonzero(on)
    y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
    np.savez_compressed(os.path.join(OUT[0], name + ".npz"), col=im[y0:y1, x0:x1], anchor=np.array([cw / 2 - x0, ch - anchor_px - y0]), mpp=MPP)
    return {"name": name, "col": im[y0:y1, x0:x1]}


def main():
    OUT[0] = sys.argv[1]
    os.makedirs(OUT[0], exist_ok=True)
    T.MPP, T.SS, C.SS = MPP, 2, 2
    C.CLOSE[0], T.CLOSE_ONLY[0] = surface, keep
    sc = C.reset()
    tmp = "/tmp/close_%d.exr" % os.getpid()
    for n in sys.argv[2].split(","):
        cut = n.endswith("_cut")
        t = time.time()
        if os.path.exists(os.path.join(OUT[0], n + ".npz")) and "--again" not in sys.argv:
            continue
        if (n[:-4] if cut else n) not in T.KINDS:
            print("NOT IN THE KIT", n, flush=True)
            continue
        c = T.build_one(n[:-4] if cut else n, sc, tmp, cut=cut)
        print(n, c["col"].shape[1], "x", c["col"].shape[0], "%.0f s" % (time.time() - t), flush=True)


if __name__ == "__main__":
    main()
