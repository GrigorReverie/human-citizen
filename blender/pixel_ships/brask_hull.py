"""The Brask's outside for V3, from her full Blender model (brask-r10: a2 hull, art details) with the changes Grigor asked
for on 12-31 (hull15: clean roof, docking port in the right side, flat hatch over the lift).

Game axes as mule.py: X east (her nose), Y north (her left), Z up, origin on the ground under her. She stands level with
her legs bent (KNEEL), so her flying and her parked pictures line up: nothing jumps at touch-down.
"""
import math
import os
import sys

import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
R10 = os.path.join(HERE, "..", "..", "brask-r10")
for p in (HERE, R10, os.path.join(HERE, "..", "pixel_critters"), os.path.join(HERE, "..", "pixel_town")):
    if p not in sys.path:
        sys.path.insert(0, p)
import critters as C  # noqa: E402
import town as T  # noqa: E402
import kit  # noqa: E402
import a2  # noqa: E402
import art  # noqa: E402
import art_look  # noqa: E402
import brask_hull15  # noqa: E402

KNEEL = 2.0                     # how far she sits down on her legs when landed (m)
a2.KNEEL_F = a2.KNEEL_R = KNEEL
UP = a2.LIFT - KNEEL            # her own frame -> height over the ground
LIVERY = "trader"
_patched = [False]
GLASS = (0.17, 0.25, 0.29)


def to_modes(m):
    """an art material (Principled, all its paint and wear) -> the four things the pictures need: colour, normal, height, glow"""
    if m.get("v3"):
        return m
    m["v3"] = 1
    nt = m.node_tree
    N, L = nt.nodes, nt.links
    out = next((n for n in N if n.type == "OUTPUT_MATERIAL"), None) or N.new("ShaderNodeOutputMaterial")
    p = next((n for n in N if n.type == "BSDF_PRINCIPLED"), None)
    base, glow, alpha, rgb = None, None, 1.0, (0.5, 0.5, 0.5, 1.0)
    if p is not None:
        s = p.inputs["Base Color"]
        base = s.links[0].from_socket if s.links else None
        rgb = tuple(s.default_value)
        if p.inputs["Emission Strength"].default_value > 0.05 and max(p.inputs["Emission Color"].default_value[:3]) > 0.02:
            glow = tuple(p.inputs["Emission Color"].default_value)
        if p.inputs["Metallic"].default_value > 0.4 and base is None:       # bare metal has no sky to mirror here: a mid grey
            rgb = tuple(c * 0.85 + 0.05 for c in rgb[:3]) + (1.0,)
    if m.name.startswith(("window", "glass")):
        base, rgb, alpha = None, tuple(C.srgb_to_lin(GLASS)) + (1.0,), 0.72
    m["glow"] = 1 if glow else 0
    for l in list(out.inputs["Surface"].links):
        L.remove(l)
    e_col = N.new("ShaderNodeEmission")
    e_col.inputs[1].default_value = 1.0
    if glow:
        k = max(glow[:3])
        e_col.inputs[0].default_value = tuple(c / k for c in glow[:3]) + (1.0,)
    elif base is not None:
        L.new(base, e_col.inputs[0])
    else:
        e_col.inputs[0].default_value = rgb
    geo = N.new("ShaderNodeNewGeometry")
    vt = N.new("ShaderNodeVectorTransform")
    vt.vector_type, vt.convert_from, vt.convert_to = "NORMAL", "WORLD", "CAMERA"
    L.new(geo.outputs["Normal"], vt.inputs[0])
    ma = N.new("ShaderNodeVectorMath")
    ma.operation = "MULTIPLY_ADD"
    ma.inputs[1].default_value = ma.inputs[2].default_value = (0.5, 0.5, 0.5)
    L.new(vt.outputs[0], ma.inputs[0])
    e_n = N.new("ShaderNodeEmission")
    L.new(ma.outputs[0], e_n.inputs[0])
    sp = N.new("ShaderNodeSeparateXYZ")
    L.new(geo.outputs["Position"], sp.inputs[0])
    mr = N.new("ShaderNodeMapRange")
    mr.inputs["From Min"].default_value = BASE[0]
    mr.inputs["From Max"].default_value = BASE[0] + C.HGT[0]
    L.new(sp.outputs["Z"], mr.inputs["Value"])
    e_h = N.new("ShaderNodeEmission")
    L.new(mr.outputs[0], e_h.inputs[0])
    mode = N.new("ShaderNodeValue")
    mode.name = "mode"
    last = e_col.outputs[0]
    if alpha < 1.0:
        tr = N.new("ShaderNodeBsdfTransparent")
        mx = N.new("ShaderNodeMixShader")
        mx.inputs[0].default_value = alpha
        L.new(tr.outputs[0], mx.inputs[1])
        L.new(last, mx.inputs[2])
        last = mx.outputs[0]
    for lim, e in ((0.5, e_n), (1.5, e_h)):
        gt = N.new("ShaderNodeMath")
        gt.operation = "GREATER_THAN"
        gt.inputs[1].default_value = lim
        L.new(mode.outputs[0], gt.inputs[0])
        mx = N.new("ShaderNodeMixShader")
        L.new(gt.outputs[0], mx.inputs[0])
        L.new(last, mx.inputs[1])
        L.new(e.outputs[0], mx.inputs[2])
        last = mx.outputs[0]
    L.new(last, out.inputs["Surface"])
    C.MATS.append(m)
    return m


BASE = [0.0]                   # height the B channel starts at (flying pictures reach below their own origin)


def clear():
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob, do_unlink=True)
    C.MATS.clear()
    for coll in (bpy.data.materials, bpy.data.meshes, bpy.data.curves):
        for d in list(coll):
            coll.remove(d)
    kit.MATS.clear()
    art.CUTMAT = None
    art.ATTACH.clear()
    a2.BAYS.clear()
    a2.CUTS.clear()


def build(ramp=0.0, tilt=0.0, gear=0.0, hot=False, detail=True):
    """her whole outside; ramp 0 down .. 1 shut, tilt 0 pods level .. 1 down, gear 0 out .. 1 folded -> list of objects"""
    if not _patched[0]:
        brask_hull15.patch(a2)
        _patched[0] = True
    before = set(bpy.data.objects)
    a2.build(gear, 0.0, ramp_pose=ramp, kneel=1.0, tilt=tilt)
    if detail:
        art.apply(LIVERY, 0, landed=gear < 0.5, glow=5.0 if hot else 0.0)
    for n, c in {"steel": 0.22, "plate": 0.18, "hull": 0.25, "frame": 0.31}.items():      # bare metal: the model's own greys burn white in the valley's sun
        m = bpy.data.materials.get(n)
        if m is not None and "Principled BSDF" in m.node_tree.nodes:
            m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (c * 0.99, c, c * 1.03, 1.0)
    bpy.context.view_layer.update()
    obs = []
    for o in [o for o in bpy.data.objects if o not in before]:
        if o.hide_render or o.name.endswith("_cut"):
            continue
        if o.type in ("MESH", "CURVE", "FONT"):
            obs.append(o)
        elif o.type != "EMPTY":
            bpy.data.objects.remove(o, do_unlink=True)
    return obs


def bake(obs):
    """modifiers applied, one plain mesh each, standing where it stood (so that cutting and turning her is simple)"""
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    out = []
    for o in obs:
        me = bpy.data.meshes.new_from_object(o.evaluated_get(dg), preserve_all_data_layers=True, depsgraph=dg)
        if not me.polygons:
            bpy.data.meshes.remove(me)
            continue
        n = bpy.data.objects.new(o.name + "_v", me)
        n["part"] = o.name
        bpy.context.scene.collection.objects.link(n)
        n.matrix_world = o.matrix_world.copy()
        out.append(n)
    for o in list(bpy.data.objects):
        if o not in out and o.type != "EMPTY" and o.name != "root":
            bpy.data.objects.remove(o, do_unlink=True)
    bpy.context.view_layer.update()
    return out


def part_of(name):
    """which moving picture an object belongs to: ramp, one of the four pods, or the body"""
    if name.startswith("RAMP_"):
        return "ramp"
    for pre, a in (("fpod", "f"), ("fcheek", "f"), ("rpod", "r"), ("rcheek", "r")):
        for h in ("A_", "ART_", "ENG_", "ST_"):
            if name.startswith(h + pre):
                return "pod_" + a + ("s" if "-1" in name[len(h + pre):len(h + pre) + 3] else "p")
    return "body"


ACTIVE = {"body": "A_hull", "pod_fs": "A_fpod-1", "pod_fp": "A_fpod1", "pod_rs": "A_rpod-1", "pod_rp": "A_rpod1"}


def join(obs):
    """one object per moving part (fast to draw and to turn), each in its own frame, so the paint stays put on it"""
    host = dict(art.HOST)
    groups = {}
    for o in obs:
        n = o.get("part", o.name)
        k = part_of(n)
        if k == "body" and str(host.get(n, "")).startswith(("A_fpod", "A_rpod")):
            k = part_of(host[n])
        groups.setdefault(k, []).append(o)
    out = {}
    for k, os_ in groups.items():
        act = next((o for o in os_ if o.get("part") == ACTIVE.get(k)), os_[0])
        bpy.ops.object.select_all(action="DESELECT")
        for o in os_:
            o.select_set(True)
        bpy.context.view_layer.objects.active = act
        bpy.ops.object.join()
        act.name = k
        out[k] = act
    bpy.context.view_layer.update()
    return out


def ready(b, parts):
    """hand the parts to a picture maker: under its root, all materials able to show colour, normal, height, glow"""
    for o in parts:
        C.attach(o, b.root)
        for s in o.material_slots:
            if s.material is not None:
                to_modes(s.material)
