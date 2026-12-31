"""Pixel pivot: Blender animals rendered as 8-direction pixel sheets for the game's pieces shader.

  python3 blender/pixel_critters/critters.py <species: grazer|bird> <out dir: godot-game/game/pixel/critters>

Runs on the bpy module (Blender 5.3.1, same as the PC). One rigid low-poly animal built from parts on pivots
(at 5 cm per texel the animal is ~30 px long, so parts on pivots read as well as a skinned rig), posed per frame
in code, seen through the game camera (orthographic, 35 deg down) in 8 headings. Cycles writes the diffuse colour,
normal and height as three emission renders (the colour, the camera-space normal, the height); they become:
  <species>_col.png  display colour + alpha (the game shows colours as written)
  <species>_nh.png   R,G view-space normal x,y (0.5 + 0.5 n), B height above the ground / hgt, A 255
  <species>.json     cw, ch, m_per_px, anchor_px, hgt, moves {name: [first column, frames, fps, loop]}
Rows follow CaptainSprite: row = round(atan2(-d.right, -d.fwd) / 45 deg) mod 8 (row 0 faces the viewer).
"""
import json
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Euler, Matrix, Vector

# Grigor's PC runs these in its own Blender (no OpenEXR / Pillow there): EXRs are read back through Blender itself and
# the PC run writes numpy cells that the cloud packs into PNG atlases (see pixel_town/town.py --cells / --pack-cells)
try:
    import OpenEXR
except ImportError:
    OpenEXR = None
try:
    from PIL import Image
except ImportError:
    Image = None



def _atlas_bleed():
    """tools/atlas_bleed.py: copy sprite edges out into the clear area (no bright rims under linear filtering)"""
    import importlib.util
    p = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "godot-game", "game", "tools", "atlas_bleed.py")
    sp = importlib.util.spec_from_file_location("atlas_bleed", p)
    m = importlib.util.module_from_spec(sp)
    sp.loader.exec_module(m)
    return m.bleed

def script_args():
    """Arguments after "--" when run inside blender.exe (-b --python x.py -- a b), else after the script."""
    return sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]


def use_gpu(sc):
    """Real Blender with a graphics card (the PC): Cycles on OptiX / CUDA. Quietly stays on CPU otherwise."""
    try:
        pr = bpy.context.preferences.addons["cycles"].preferences
        for kind in ("OPTIX", "CUDA", "HIP", "ONEAPI", "METAL"):
            try:
                pr.compute_device_type = kind
            except TypeError:
                continue
            pr.get_devices()
            devs = [d for d in pr.devices if d.type == kind]
            if devs:
                for d in pr.devices:
                    d.use = d.type == kind
                sc.cycles.device = "GPU"
                print("cycles gpu", kind, [d.name for d in devs])
                return True
    except Exception as e:  # noqa: BLE001
        print("cycles gpu unavailable:", e)
    return False

PITCH = 35.0
SS = 2                     # render at 2x, box down to the sheet


def srgb_to_lin(c):
    c = np.asarray(c, float)
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def lin_to_srgb(c):
    c = np.clip(c, 0.0, 1.0)
    return np.where(c <= 0.0031308, c * 12.92, 1.055 * np.power(c, 1.0 / 2.4) - 0.055)


# ------------------------------------------------------------------ scene
def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = 6
    sc.cycles.use_denoising = False
    sc.cycles.max_bounces = 0
    sc.render.film_transparent = True
    sc.render.filter_size = 0.6
    im = sc.render.image_settings
    im.media_type = "IMAGE"
    im.file_format = "OPEN_EXR"
    im.color_mode = "RGBA"
    im.color_depth = "32"
    im.exr_codec = "ZIP"
    w = bpy.data.worlds.new("w")
    sc.world = w
    return sc


HGT = [1.0]                 # height the B channel spans (set per species before build)
MATS = []


SOFT = ("cl", "rope", "salt", "crust", "bleach", "food", "wick", "crate", "fish", "hide", "wood", "pallet", "spool", "drum", "cable", "sack", "tyre", "hose", "rag", "board", "plank", "net", "rope", "cloth", "slab", "wheel", "bed")     # these wear and gather dust but never rust
CLOSE = [None]       # the close view (pixel_town/close.py): f(nt, geo, sep, out, name) adds what is too small for 6 cm a texel
WEAR = [None]        # set before making materials: dict(rust=0..1, dust=0..1, streak=0..1, fade=0..1, dust_rgb, rust_rgb), see worn()


def worn(nt, geo, sep, out, w):
    """The wear layer any item can take: uneven faded paint, dark streaks running down, rust where paint has gone, dust
    settled on top and thrown up from the ground. Patches are 10 cm and more, so they survive at 6 cm a texel."""
    N, L = nt.nodes.new, nt.links.new

    def noise(scale, stretch, seed, detail=2.0):
        mp = N("ShaderNodeMapping")
        mp.inputs["Scale"].default_value = stretch
        mp.inputs["Location"].default_value = (seed * 7.3, seed * 3.1, seed * 5.7)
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

    def op(kind, a, b):
        m = N("ShaderNodeMath")
        m.operation = kind
        L(a, m.inputs[0])
        if isinstance(b, float):
            m.inputs[1].default_value = b
        else:
            L(b, m.inputs[1])
        return m.outputs[0]

    def mix(a, rgb, f):
        m = N("ShaderNodeMix")
        m.data_type = "RGBA"
        L(f, m.inputs["Factor"])
        L(a, m.inputs["A"])
        m.inputs["B"].default_value = list(srgb_to_lin(rgb)) + [1.0]
        return m.outputs["Result"]
    s = w.get("seed", 1)
    z = N("ShaderNodeSeparateXYZ")
    L(geo.outputs["Position"], z.inputs[0])
    up = ramp(sep.outputs["Z"], 0.25, 0.95)
    out = mix(out, w.get("fade_rgb", (0.80, 0.62, 0.50)), op("MULTIPLY", ramp(noise(1.6, (1, 1, 1), s), 0.38, 0.66), 0.42 * w.get("fade", 0.6)))
    side = ramp(sep.outputs["Z"], 0.75, 0.2)
    st = op("MULTIPLY", ramp(noise(3.6, (1, 1, 0.16), s + 1), 0.52, 0.64), side)
    out = mix(out, w.get("streak_rgb", (0.22, 0.12, 0.10)), op("MULTIPLY", st, 0.62 * w.get("streak", 0.6)))
    r = w.get("rust", 0.5)
    pat = ramp(noise(2.7, (1, 1, 0.8), s + 2, 3.0), 0.68 - 0.16 * r, 0.71 - 0.16 * r)
    out = mix(out, w.get("rust_rgb", (0.40, 0.20, 0.12)), op("MULTIPLY", pat, 0.85))
    core = ramp(noise(2.7, (1, 1, 0.8), s + 2, 3.0), 0.74 - 0.16 * r, 0.77 - 0.16 * r)
    out = mix(out, w.get("bare_rgb", (0.58, 0.36, 0.22)), op("MULTIPLY", core, 0.8))
    d = w.get("dust", 0.6)
    low = ramp(z.outputs["Z"], w.get("splash", 0.75), 0.05)
    nd = noise(2.2, (1, 1, 1), s + 3)
    dust = op("MULTIPLY", op("MAXIMUM", op("MULTIPLY", up, 0.75), low), ramp(nd, 0.32, 0.62, 0.25, 1.0))
    return mix(out, w.get("dust_rgb", (0.74, 0.52, 0.35)), op("MULTIPLY", dust, d))


def mat(name, rgb, belly=None, back=None, grad=None):
    """Display colour rgb; belly = paler colour where the surface faces down, back = darker on top. The material
    emits its colour, its camera-space normal (0.5 + 0.5 n) or its height / HGT, picked by its "mode" value."""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    for n in list(nt.nodes):
        nt.nodes.remove(n)
    outn = nt.nodes.new("ShaderNodeOutputMaterial")
    lin = list(srgb_to_lin(rgb)) + [1.0]
    geo = nt.nodes.new("ShaderNodeNewGeometry")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(geo.outputs["Normal"], sep.inputs[0])
    col = nt.nodes.new("ShaderNodeRGB")
    col.outputs[0].default_value = lin
    out = col.outputs[0]
    for other, lo, hi in ((back, 0.45, 0.9), (belly, -0.05, -0.55)):
        if other is None:
            continue
        mr = nt.nodes.new("ShaderNodeMapRange")
        mr.inputs["From Min"].default_value = lo
        mr.inputs["From Max"].default_value = hi
        nt.links.new(sep.outputs["Z"], mr.inputs["Value"])
        oc = nt.nodes.new("ShaderNodeRGB")
        oc.outputs[0].default_value = list(srgb_to_lin(other)) + [1.0]
        mx = nt.nodes.new("ShaderNodeMix")
        mx.data_type = "RGBA"
        nt.links.new(mr.outputs[0], mx.inputs["Factor"])
        nt.links.new(out, mx.inputs["A"])
        nt.links.new(oc.outputs[0], mx.inputs["B"])
        out = mx.outputs["Result"]
    if grad is not None:             # (tip colour, height): base colour at the ground, tip colour at that height
        spz = nt.nodes.new("ShaderNodeSeparateXYZ")
        nt.links.new(geo.outputs["Position"], spz.inputs[0])
        mr = nt.nodes.new("ShaderNodeMapRange")
        mr.inputs["From Min"].default_value = 0.0
        mr.inputs["From Max"].default_value = grad[1]
        nt.links.new(spz.outputs["Z"], mr.inputs["Value"])
        oc = nt.nodes.new("ShaderNodeRGB")
        oc.outputs[0].default_value = list(srgb_to_lin(grad[0])) + [1.0]
        mx = nt.nodes.new("ShaderNodeMix")
        mx.data_type = "RGBA"
        nt.links.new(mr.outputs[0], mx.inputs["Factor"])
        nt.links.new(out, mx.inputs["A"])
        nt.links.new(oc.outputs[0], mx.inputs["B"])
        out = mx.outputs["Result"]
    if WEAR[0] and not any(k in name for k in ("glow", "water", "wet", "stain")):
        soft = any(k in name for k in SOFT)
        out = worn(nt, geo, sep, out, dict(WEAR[0], rust=-1.5) if soft else WEAR[0])
    if CLOSE[0]:
        out = CLOSE[0](nt, geo, sep, out, name)
    e_col = nt.nodes.new("ShaderNodeEmission")
    nt.links.new(out, e_col.inputs["Color"])
    vt = nt.nodes.new("ShaderNodeVectorTransform")
    vt.vector_type = "NORMAL"
    vt.convert_from = "WORLD"
    vt.convert_to = "CAMERA"
    nt.links.new(geo.outputs["Normal"], vt.inputs[0])
    ma = nt.nodes.new("ShaderNodeVectorMath")
    ma.operation = "MULTIPLY_ADD"
    ma.inputs[1].default_value = (0.5, 0.5, 0.5)
    ma.inputs[2].default_value = (0.5, 0.5, 0.5)
    nt.links.new(vt.outputs[0], ma.inputs[0])
    e_n = nt.nodes.new("ShaderNodeEmission")
    nt.links.new(ma.outputs[0], e_n.inputs["Color"])
    sp2 = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(geo.outputs["Position"], sp2.inputs[0])
    dv = nt.nodes.new("ShaderNodeMath")
    dv.operation = "DIVIDE"
    dv.inputs[1].default_value = HGT[0]
    nt.links.new(sp2.outputs["Z"], dv.inputs[0])
    e_h = nt.nodes.new("ShaderNodeEmission")
    nt.links.new(dv.outputs[0], e_h.inputs["Color"])
    mode = nt.nodes.new("ShaderNodeValue")
    mode.name = "mode"
    gt1 = nt.nodes.new("ShaderNodeMath")
    gt1.operation = "GREATER_THAN"
    gt1.inputs[1].default_value = 0.5
    nt.links.new(mode.outputs[0], gt1.inputs[0])
    gt2 = nt.nodes.new("ShaderNodeMath")
    gt2.operation = "GREATER_THAN"
    gt2.inputs[1].default_value = 1.5
    nt.links.new(mode.outputs[0], gt2.inputs[0])
    m1 = nt.nodes.new("ShaderNodeMixShader")
    nt.links.new(gt1.outputs[0], m1.inputs[0])
    nt.links.new(e_col.outputs[0], m1.inputs[1])
    nt.links.new(e_n.outputs[0], m1.inputs[2])
    m2 = nt.nodes.new("ShaderNodeMixShader")
    nt.links.new(gt2.outputs[0], m2.inputs[0])
    nt.links.new(m1.outputs[0], m2.inputs[1])
    nt.links.new(e_h.outputs[0], m2.inputs[2])
    nt.links.new(m2.outputs[0], outn.inputs["Surface"])
    MATS.append(m)
    return m


def set_mode(v):
    for m in MATS:
        m.node_tree.nodes["mode"].outputs[0].default_value = v


def empty(name, loc, parent=None):
    e = bpy.data.objects.new(name, None)
    bpy.context.scene.collection.objects.link(e)
    e.location = loc
    if parent is not None:
        e.parent = parent
        e.location = Vector(loc) - parent.matrix_world.translation
    bpy.context.view_layer.update()
    return e


def attach(ob, parent):
    bpy.context.view_layer.update()
    mw = ob.matrix_world.copy()
    ob.parent = parent
    ob.matrix_parent_inverse = parent.matrix_world.inverted()
    ob.matrix_world = mw


def blob(name, centre, size, m, parent, rot=(0, 0, 0), segs=12):
    """Ellipsoid of full size (x, y, z) metres."""
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segs, ring_count=max(6, segs // 2), radius=0.5, location=centre)
    ob = bpy.context.object
    ob.name = name
    ob.scale = size
    ob.rotation_euler = rot
    ob.data.materials.append(m)
    bpy.ops.object.shade_smooth()
    attach(ob, parent)
    return ob


def limb(name, a, b, r0, r1, m, parent, segs=8):
    """Tapered round limb from point a to point b."""
    a = Vector(a)
    b = Vector(b)
    d = b - a
    bpy.ops.mesh.primitive_cone_add(vertices=segs, radius1=r0, radius2=r1, depth=d.length, location=(a + b) / 2)
    ob = bpy.context.object
    ob.name = name
    ob.rotation_euler = d.to_track_quat("Z", "Y").to_euler()
    ob.data.materials.append(m)
    bpy.ops.object.shade_smooth()
    attach(ob, parent)
    # round caps so joints read smooth
    for p, r in ((a, r0), (b, r1)):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=segs, ring_count=5, radius=r, location=p)
        c = bpy.context.object
        c.name = name + "_cap"
        c.data.materials.append(m)
        bpy.ops.object.shade_smooth()
        attach(c, parent)
    return ob


# ------------------------------------------------------------------ species
class Grazer:
    """Dune grazer: a hoofed herd animal of the desert flats, oryx-sized (shoulder 1.1 m, 1.9 m long: built at
    0.72 / 1.25 m and scaled 1.5). Pale cream-grey hide that stands out on red sand, white belly, dark upper legs and
    face mask, long swept-back horns. Faces +X, origin on the ground between its feet."""
    cw, ch, mpp, anchor_px, hgt = 64, 62, 0.05, 15, 2.4
    scale = 1.5
    moves = [("idle", 4, 3, "pingpong"), ("walk", 8, 9, "loop"), ("graze", 6, 4, "loop"), ("flee", 6, 14, "loop")]

    def build(self):
        hide = mat("hide", (0.84, 0.79, 0.70), belly=(0.96, 0.94, 0.89), back=(0.72, 0.66, 0.57))
        leg = mat("leg", (0.36, 0.27, 0.21))
        shin = mat("shin", (0.88, 0.85, 0.78))
        dark = mat("dark", (0.20, 0.15, 0.12))
        horn = mat("horn", (0.22, 0.19, 0.17))
        pale = mat("pale", (0.30, 0.23, 0.18))
        self.root = empty("root", (0, 0, 0))
        b = self.body = empty("body", (0, 0, 0.76), self.root)
        blob("torso", (-0.05, 0, 0.78), (0.95, 0.34, 0.36), hide, b)
        blob("haunch", (-0.32, 0, 0.80), (0.42, 0.33, 0.38), hide, b)
        blob("chest", (0.24, 0, 0.78), (0.40, 0.30, 0.40), hide, b)
        self.neck = empty("neck", (0.36, 0, 0.86), b)
        limb("neck_l", (0.36, 0, 0.86), (0.64, 0, 1.14), 0.12, 0.08, hide, self.neck)
        self.head = empty("head", (0.64, 0, 1.14), self.neck)
        blob("skull", (0.68, 0, 1.15), (0.26, 0.17, 0.19), hide, self.head)
        limb("muzzle", (0.72, 0, 1.13), (0.90, 0, 1.06), 0.075, 0.05, pale, self.head)
        blob("nose", (0.91, 0, 1.06), (0.06, 0.07, 0.06), dark, self.head)
        for s in (-1, 1):
            limb("ear%d" % s, (0.64, 0.06 * s, 1.21), (0.58, 0.19 * s, 1.25), 0.035, 0.015, hide, self.head, 6)
            limb("horn%d_a" % s, (0.66, 0.045 * s, 1.22), (0.52, 0.07 * s, 1.46), 0.03, 0.022, horn, self.head, 6)
            limb("horn%d_b" % s, (0.52, 0.07 * s, 1.46), (0.34, 0.08 * s, 1.62), 0.022, 0.008, horn, self.head, 6)
        self.tail = empty("tail", (-0.50, 0, 0.88), b)
        limb("tail_l", (-0.50, 0, 0.88), (-0.60, 0, 0.70), 0.035, 0.03, dark, self.tail, 6)
        self.legs = {}
        for name, x, y in (("LF", 0.24, 0.11), ("RF", 0.24, -0.11), ("LR", -0.34, 0.11), ("RR", -0.34, -0.11)):
            front = name[1] == "F"
            hip = empty("hip_" + name, (x, y, 0.70), b)
            kx = x + (0.02 if front else -0.06)
            knee = empty("knee_" + name, (kx, y, 0.38), hip)
            limb("up_" + name, (x, y, 0.70), (kx, y, 0.38), 0.07 if front else 0.09, 0.035, leg, hip, 8)
            limb("lo_" + name, (kx, y, 0.38), (kx + (0.0 if front else 0.04), y, 0.06), 0.035, 0.026, shin, knee, 6)
            blob("hoof_" + name, (kx + (0.01 if front else 0.05), y, 0.025), (0.06, 0.05, 0.05), dark, knee, segs=8)
            self.legs[name] = (hip, knee)

    def pose(self, move, f, n):
        p = f / n
        tau = 2 * math.pi
        rest = {"bz": 0.0, "bp": 0.0, "neck": 0.0, "head": 0.0, "tail": 0.0}
        legs = {k: (0.0, 0.0) for k in self.legs}
        if move == "idle":
            s = math.sin(p * math.pi)                # ping-pong breathing + a little look around
            rest["bz"] = 0.006 * s
            rest["neck"] = -0.05 * s
            rest["head"] = 0.10 * s
            rest["tail"] = 0.25 * s
        elif move == "walk":
            off = {"LR": 0.0, "LF": 0.25, "RR": 0.5, "RF": 0.75}
            for k, o in off.items():
                ph = tau * (p + o)
                up = -0.32 * math.sin(ph)
                knee = 0.65 * max(0.0, math.cos(ph)) ** 2
                legs[k] = (up, knee if k[1] == "F" else knee * 0.8)
            rest["bz"] = 0.012 * math.cos(2 * tau * p)
            rest["neck"] = 0.06 * math.sin(2 * tau * p)
            rest["tail"] = 0.15 * math.sin(tau * p)
        elif move == "graze":
            rest["bp"] = 0.14                         # chest dips
            rest["bz"] = -0.03
            rest["neck"] = 1.95 + 0.05 * math.sin(tau * p)
            rest["head"] = 0.45 + 0.12 * math.sin(tau * p * 2)
            legs["LF"] = (-0.18, 0.05)
            legs["RF"] = (0.10, 0.0)
            rest["tail"] = 0.2 * math.sin(tau * p)
        elif move == "flee":
            ph = tau * p
            for k, o in {"LF": 0.0, "RF": 0.08, "LR": 0.5, "RR": 0.58}.items():
                a = ph + tau * o
                up = -0.5 * math.sin(a)
                knee = 0.6 * max(0.0, math.cos(a)) ** 2
                legs[k] = (up, knee)
            rest["bz"] = 0.06 * max(0.0, math.sin(2 * ph)) + 0.02
            rest["bp"] = 0.10 * math.sin(ph)
            rest["neck"] = 0.35 + 0.08 * math.sin(ph)
            rest["tail"] = -0.9
        self.body.location.z = 0.76 + rest["bz"]
        self.body.rotation_euler = (0, rest["bp"], 0)
        self.neck.rotation_euler = (0, rest["neck"], 0)
        self.head.rotation_euler = (0, rest["head"], 0)
        self.tail.rotation_euler = (0, rest["tail"], 0)
        for k, (hip, knee) in self.legs.items():
            hip.rotation_euler = (0, legs[k][0], 0)
            knee.rotation_euler = (0, legs[k][1] if k[1] == "F" else -legs[k][1] * 0.6 + legs[k][1] * 0.0, 0)
            if k[1] == "R":
                knee.rotation_euler = (0, -legs[k][1], 0)   # hocks bend the other way: hoof swings back under


class Bird:
    """Wreck crow: a dark scavenger bird (wingspan 1.4 m) circling over wrecks. Flap and glide frames, seen from
    the game camera at any height (the picture is drawn at its height up the sky)."""
    cw, ch, mpp, anchor_px, hgt = 36, 30, 0.05, 15, 1.0
    moves = [("flap", 6, 10, "loop"), ("glide", 2, 2, "pingpong")]

    def build(self):
        body = mat("plume", (0.17, 0.15, 0.15), belly=(0.30, 0.27, 0.25), back=(0.12, 0.11, 0.11))
        beak = mat("beak", (0.55, 0.50, 0.42))
        self.root = empty("root", (0, 0, 0))
        b = self.body = empty("body", (0, 0, 0.0), self.root)
        blob("trunk", (0.0, 0, 0.0), (0.42, 0.14, 0.13), body, b)
        blob("head", (0.24, 0, 0.03), (0.12, 0.09, 0.09), body, b)
        limb("beak", (0.29, 0, 0.03), (0.38, 0, 0.01), 0.025, 0.006, beak, b, 6)
        self.tail = empty("tail", (-0.2, 0, 0.0), b)
        bpy.ops.mesh.primitive_plane_add(size=1, location=(-0.32, 0, 0.0))
        t = bpy.context.object
        t.scale = (0.22, 0.20, 1)
        t.data.materials.append(body)
        attach(t, self.tail)
        self.wings = {}
        for s in (1, -1):
            sh = empty("sh%d" % s, (0.04, 0.06 * s, 0.03), b)
            bpy.ops.mesh.primitive_plane_add(size=1, location=(0.0, 0.06 * s + 0.17 * s, 0.03))
            inner = bpy.context.object
            inner.scale = (0.24, 0.34, 1)
            inner.data.materials.append(body)
            attach(inner, sh)
            el = empty("el%d" % s, (0.0, 0.40 * s, 0.03), sh)
            bpy.ops.mesh.primitive_plane_add(size=1, location=(-0.04, 0.40 * s + 0.15 * s, 0.03))
            outer = bpy.context.object
            outer.scale = (0.18, 0.30, 1)
            outer.rotation_euler = (0, 0, -0.25 * s)
            outer.data.materials.append(body)
            attach(outer, el)
            self.wings[s] = (sh, el)

    def pose(self, move, f, n):
        p = f / n
        if move == "flap":
            a = math.sin(2 * math.pi * p)
            up, fold = 0.75 * a, 0.35 * max(0.0, -a)
            self.body.location.z = -0.03 * a
        else:
            up, fold = 0.08 + 0.04 * math.sin(math.pi * p), 0.0
            self.body.location.z = 0.0
        for s, (sh, el) in self.wings.items():
            sh.rotation_euler = (up * s, 0, 0)
            el.rotation_euler = (-fold * s + 0.15 * up * s, 0, 0)
        self.tail.rotation_euler = (0, -0.05, 0)


SPECIES = {"grazer": Grazer, "bird": Bird}


# ------------------------------------------------------------------ camera + passes
def camera(sp):
    cam_d = bpy.data.cameras.new("cam")
    cam_d.type = "ORTHO"
    cam = bpy.data.objects.new("cam", cam_d)
    bpy.context.scene.collection.objects.link(cam)
    cam.rotation_euler = (math.radians(90.0 - PITCH), 0, 0)
    bpy.context.view_layer.update()
    rot = cam.matrix_world.to_3x3()
    up = rot @ Vector((0, 1, 0))
    view = rot @ Vector((0, 0, -1))
    target = up * ((sp.ch / 2.0 - sp.anchor_px) * sp.mpp)
    cam.location = target - view * 30.0
    cam_d.ortho_scale = max(sp.cw, sp.ch) * sp.mpp
    cam_d.clip_end = 100
    sc = bpy.context.scene
    sc.camera = cam
    sc.render.resolution_x = sp.cw * SS
    sc.render.resolution_y = sp.ch * SS
    sc.render.resolution_percentage = 100
    return cam


def read_exr(path):
    if OpenEXR is None:
        # Blender's own reader: float pixels, rows bottom-up (OpenEXR gives them top-down)
        img = bpy.data.images.load(path, check_existing=False)
        w, h = img.size
        px = np.empty(w * h * 4, np.float32)
        img.pixels.foreach_get(px)
        bpy.data.images.remove(img)
        return px.reshape(h, w, 4)[::-1].copy()
    f = OpenEXR.File(path)
    ch = f.channels()
    k = "RGBA" if "RGBA" in ch else list(ch.keys())[0]
    return np.asarray(ch[k].pixels, dtype=np.float32)


def render_frame(sc, tmp):
    """Colour (linear), normal xyz in camera space, height / HGT, alpha."""
    res = []
    for mode in (0, 1, 2):
        set_mode(mode)
        sc.render.filepath = tmp
        bpy.ops.render.render(write_still=True)
        res.append(read_exr(tmp))
    a = res[0][..., 3]
    un = np.maximum(a[..., None], 1e-6)
    col = res[0][..., :3] / un
    nv = res[1][..., :3] / un * 2.0 - 1.0
    hh = res[2][..., 0] / np.maximum(a, 1e-6)
    return a, col, nv, hh


def box(x, a):
    h, w = a.shape
    wsum = a.reshape(h // SS, SS, w // SS, SS).sum(axis=(1, 3))
    if x.ndim == 2:
        s = (x * a).reshape(h // SS, SS, w // SS, SS).sum(axis=(1, 3))
    else:
        s = (x * a[..., None]).reshape(h // SS, SS, w // SS, SS, x.shape[2]).sum(axis=(1, 3))
        wsum = wsum[..., None]
    return s / np.maximum(wsum, 1e-6)


def main():
    species = sys.argv[1] if len(sys.argv) > 1 else "grazer"
    out = sys.argv[2] if len(sys.argv) > 2 else "/tmp/critters"
    os.makedirs(out, exist_ok=True)
    sc = reset()
    sp = SPECIES[species]()
    HGT[0] = sp.hgt
    sp.build()
    sp.root.scale = (getattr(sp, "scale", 1.0),) * 3
    cam = camera(sp)
    cols = sum(m[1] for m in sp.moves)
    W, H = sp.cw * cols, sp.ch * 8
    col_img = np.zeros((H, W, 4), np.uint8)
    nh_img = np.zeros((H, W, 4), np.uint8)
    tmp = "/tmp/critter_frame.exr"
    cam_rot = None
    meta = {"species": species, "cw": sp.cw, "ch": sp.ch, "m_per_px": sp.mpp, "anchor_px": sp.anchor_px,
            "hgt": sp.hgt, "rows": "captain: row = round(atan2(-d.right, -d.fwd) / 45 deg) mod 8", "moves": {},
            "source": "blender 5.3.1 (cloud bpy): blender/pixel_critters/critters.py"}
    edge = 0
    c0 = 0
    for mv, n, fps, mode in sp.moves:
        meta["moves"][mv] = [c0, n, fps, mode]
        for f in range(n):
            sp.pose(mv, f, n)
            for row in range(8):
                ang = row * math.pi / 4.0
                d = Vector((-math.sin(ang), -math.cos(ang), 0.0))      # right = +X, fwd = +Y
                sp.root.rotation_euler = (0, 0, math.atan2(d.y, d.x))
                bpy.context.view_layer.update()
                a, col, nv, hh = render_frame(sc, tmp)
                ac = a.reshape(sp.ch, SS, sp.cw, SS).mean(axis=(1, 3))
                cc = lin_to_srgb(box(col, a))
                nn = box(nv, a)
                hb = box(hh, a)
                on = ac >= 0.5
                y0, x0 = row * sp.ch, (c0 + f) * sp.cw
                cell = np.zeros((sp.ch, sp.cw, 4), np.uint8)
                cell[..., :3] = (cc * 255 + 0.5).astype(np.uint8)
                cell[..., 3] = np.where(on, 255, 0)
                col_img[y0:y0 + sp.ch, x0:x0 + sp.cw] = cell
                nl = nn[..., :2] / np.maximum(np.linalg.norm(nn, axis=2, keepdims=True)[..., :1], 1e-6)
                cell2 = np.zeros((sp.ch, sp.cw, 4), np.uint8)
                cell2[..., 0] = np.clip((nl[..., 0] * 0.5 + 0.5) * 255 + 0.5, 0, 255)
                cell2[..., 1] = np.clip((nl[..., 1] * 0.5 + 0.5) * 255 + 0.5, 0, 255)
                cell2[..., 2] = np.clip(hb * 255 + 0.5, 0, 255)
                cell2[..., 3] = 255
                nh_img[y0:y0 + sp.ch, x0:x0 + sp.cw] = cell2
                edge = max(edge, int(on[0].sum() + on[-1].sum() + on[:, 0].sum() + on[:, -1].sum()))
        c0 += n
    col_img, nh_img = _atlas_bleed()(col_img, nh_img)
    Image.fromarray(col_img).save(os.path.join(out, species + "_col.png"))
    Image.fromarray(nh_img).save(os.path.join(out, species + "_nh.png"))
    with open(os.path.join(out, species + ".json"), "w") as fh:
        json.dump(meta, fh, indent=1)
    print("sheet", W, "x", H, "edge pixels touching the cell border:", edge)


if __name__ == "__main__":
    main()
